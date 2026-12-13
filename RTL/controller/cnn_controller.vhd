
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity cnn_controller is
    port (
        ----------------------------------------------------------------------
        -- SYSTEM / IMAGE LOADER
        ----------------------------------------------------------------------
        clk              : in  std_logic;
        rst_n            : in  std_logic;
        start_i          : in  std_logic;
        img_load_start_i : in  std_logic;
        img_load_done_i  : in  std_logic;

        ----------------------------------------------------------------------
        -- MEMORY RESPONSE VALID SIGNALS
        ----------------------------------------------------------------------
        img_rd_valid_i  : in std_logic;
        conv_w_valid_i  : in std_logic;
        conv_b_valid_i  : in std_logic;
        fmap_rd_valid_i : in std_logic;
        pool_rd_valid_i : in std_logic;
        fc_w_valid_i    : in std_logic;
        fc_b_valid_i    : in std_logic;

        ----------------------------------------------------------------------
        -- STATUS
        ----------------------------------------------------------------------
        ready_o : out std_logic;
        busy_o  : out std_logic;
        done_o  : out std_logic;

        ----------------------------------------------------------------------
        -- MEMORY REQUEST / ADDRESS INTERFACES
        ----------------------------------------------------------------------
        img_addr_o    : out img_addr_t;
        img_re_o      : out std_logic;

        conv_w_addr_o : out conv_weight_addr_t;
        conv_w_re_o   : out std_logic;

        conv_b_addr_o : out conv_bias_addr_t;
        conv_b_re_o   : out std_logic;

        fmap_addr_o : out fmap_addr_t;
        fmap_we_o   : out std_logic;
        fmap_re_o   : out std_logic;

        pool_addr_o : out pool_addr_t;
        pool_we_o   : out std_logic;
        pool_re_o   : out std_logic;

        fc_w_addr_o : out fc_weight_addr_t;
        fc_w_re_o   : out std_logic;

        fc_b_addr_o : out fc_bias_addr_t;
        fc_b_re_o   : out std_logic;

        ----------------------------------------------------------------------
        -- DATAPATH CONTROL
        ----------------------------------------------------------------------
        bias_load_en_o : out std_logic;
        bias_idx_o     : out conv_bias_addr_t;

        clr_acc_o      : out std_logic;
        argmax_init_o  : out std_logic;
        load_bias_o    : out std_logic;
        mac_en_o       : out std_logic;
        fc_mode_o      : out std_logic;

        ch_sel_o       : out unsigned(1 downto 0);
        relu_en_o      : out std_logic;
        pool_en_o      : out std_logic;
        pool_first_o   : out std_logic;
        requant_en_o   : out std_logic;

        argmax_en_o    : out std_logic;
        class_idx_o    : out fc_bias_addr_t;
        out_latch_en_o : out std_logic
    );
end entity cnn_controller;

architecture rtl of cnn_controller is
    --------------------------------------------------------------------------
    -- Explicit encodings.
    --------------------------------------------------------------------------
    subtype state_t is std_logic_vector(3 downto 0);
    constant ST_IDLE             : state_t := "0000";
    constant ST_LOAD_CONV_BIAS   : state_t := "0001";
    constant ST_CONV_INIT        : state_t := "0010";
    constant ST_CONV_MAC         : state_t := "0011";
    constant ST_CONV_RELU_WB     : state_t := "0100";
    constant ST_POOL_FETCH       : state_t := "0101";
    constant ST_POOL_REQUANT_WB  : state_t := "0110";
    constant ST_FC_INIT          : state_t := "0111";
    constant ST_FC_MAC           : state_t := "1000";
    constant ST_ARGMAX_STEP      : state_t := "1001";
    constant ST_DONE             : state_t := "1010";

    signal state_reg : state_t := ST_IDLE;

    signal image_loaded : std_logic := '0';
    signal start_d      : std_logic := '0';
    signal start_rise   : std_logic;

    -- Request counters and corresponding response counters.
    signal b_issue_cnt : integer range 0 to 4 := 0;
    signal b_rsp_cnt   : integer range 0 to 4 := 0;

    signal k_issue_cnt : integer range 0 to 9 := 0;
    signal k_mac_cnt   : integer range 0 to 9 := 0;

    signal row_cnt     : integer range 0 to CONV_HEIGHT - 1 := 0;
    signal col_cnt     : integer range 0 to CONV_WIDTH - 1 := 0;
    signal ch_wb_cnt   : integer range 0 to CONV_FILTERS - 1 := 0;

    signal p_issue_cnt : integer range 0 to 4 := 0;
    signal p_rsp_cnt   : integer range 0 to 4 := 0;
    signal pool_ch_cnt : integer range 0 to CONV_FILTERS - 1 := 0;
    signal pool_row_cnt: integer range 0 to POOL_HEIGHT - 1 := 0;
    signal pool_col_cnt: integer range 0 to POOL_WIDTH - 1 := 0;

    signal feat_issue_cnt : integer range 0 to FC_INPUTS := 0;
    signal feat_mac_cnt   : integer range 0 to FC_INPUTS := 0;
    signal cls_cnt        : integer range 0 to FC_CLASSES - 1 := 0;

    signal fc_bias_prefetched : std_logic := '0';
begin
    start_rise <= start_i and not start_d;

    --------------------------------------------------------------------------
    -- COMBINATIONAL OUTPUT DECODE AND ADDRESS GENERATION
    --------------------------------------------------------------------------
    output_decode : process(
        state_reg, image_loaded, start_rise,
        b_issue_cnt, b_rsp_cnt,
        k_issue_cnt, row_cnt, col_cnt, ch_wb_cnt,
        p_issue_cnt, p_rsp_cnt, pool_ch_cnt, pool_row_cnt, pool_col_cnt,
        feat_issue_cnt, cls_cnt, fc_bias_prefetched,
        img_rd_valid_i, conv_w_valid_i, conv_b_valid_i,
        fmap_rd_valid_i, pool_rd_valid_i, fc_w_valid_i, fc_b_valid_i
    )
        variable address_i : integer;
        variable kernel_i  : integer;
        variable kr_i      : integer;
        variable kc_i      : integer;
        variable p_i       : integer;
        variable pool_y_i  : integer;
        variable pool_x_i  : integer;
    begin
        -- Safe defaults: no memory operation and no datapath update.
        ready_o <= '0';
        busy_o <= '0';
        done_o <= '0';

        img_addr_o <= (others => '0');
        img_re_o <= '0';
        conv_w_addr_o <= (others => '0');
        conv_w_re_o <= '0';
        conv_b_addr_o <= (others => '0');
        conv_b_re_o <= '0';
        fmap_addr_o <= (others => '0');
        fmap_we_o <= '0';
        fmap_re_o <= '0';
        pool_addr_o <= (others => '0');
        pool_we_o <= '0';
        pool_re_o <= '0';
        fc_w_addr_o <= (others => '0');
        fc_w_re_o <= '0';
        fc_b_addr_o <= (others => '0');
        fc_b_re_o <= '0';

        bias_load_en_o <= '0';
        bias_idx_o <= (others => '0');
        clr_acc_o <= '0';
        argmax_init_o <= '0';
        load_bias_o <= '0';
        mac_en_o <= '0';
        fc_mode_o <= '0';
        ch_sel_o <= to_unsigned(ch_wb_cnt, ch_sel_o'length);
        relu_en_o <= '0';
        pool_en_o <= '0';
        pool_first_o <= '0';
        requant_en_o <= '0';
        argmax_en_o <= '0';
        class_idx_o <= to_unsigned(cls_cnt, class_idx_o'length);
        out_latch_en_o <= '0';

        case state_reg is
            when ST_IDLE =>
                if image_loaded = '1' then
                    ready_o <= '1';
                end if;
                if image_loaded = '1' and start_rise = '1' then
                    clr_acc_o <= '1';
                    argmax_init_o <= '1';
                end if;

            when ST_LOAD_CONV_BIAS =>
                busy_o <= '1';
                if b_issue_cnt < CONV_FILTERS then
                    conv_b_re_o <= '1';
                    conv_b_addr_o <= to_unsigned(b_issue_cnt, conv_b_addr_o'length);
                end if;
                if conv_b_valid_i = '1' and b_rsp_cnt < CONV_FILTERS then
                    bias_load_en_o <= '1';
                    bias_idx_o <= to_unsigned(b_rsp_cnt, bias_idx_o'length);
                end if;

            when ST_CONV_INIT =>
                busy_o <= '1';
                load_bias_o <= '1';

            when ST_CONV_MAC =>
                busy_o <= '1';
                if k_issue_cnt < CONV_KERNEL_ELEMS then
                    kernel_i := k_issue_cnt;
                    kr_i := kernel_i / KERNEL_SIZE;
                    kc_i := kernel_i mod KERNEL_SIZE;
                    address_i := (row_cnt + kr_i) * IMG_WIDTH + col_cnt + kc_i;
                    img_addr_o <= to_unsigned(address_i, img_addr_o'length);
                    conv_w_addr_o <= to_unsigned(kernel_i, conv_w_addr_o'length);
                    img_re_o <= '1';
                    conv_w_re_o <= '1';
                end if;
                if img_rd_valid_i = '1' and conv_w_valid_i = '1' then
                    mac_en_o <= '1';
                end if;

            when ST_CONV_RELU_WB =>
                busy_o <= '1';
                relu_en_o <= '1';
                fmap_we_o <= '1';
                address_i := ch_wb_cnt * CONV_POSITIONS + row_cnt * CONV_WIDTH + col_cnt;
                fmap_addr_o <= to_unsigned(address_i, fmap_addr_o'length);

            when ST_POOL_FETCH =>
                busy_o <= '1';
                if p_issue_cnt < 4 then
                    p_i := p_issue_cnt;
                    pool_y_i := (2 * pool_row_cnt) + (p_i / 2);
                    pool_x_i := (2 * pool_col_cnt) + (p_i mod 2);
                    address_i := pool_ch_cnt * CONV_POSITIONS + pool_y_i * CONV_WIDTH + pool_x_i;
                    fmap_addr_o <= to_unsigned(address_i, fmap_addr_o'length);
                    fmap_re_o <= '1';
                end if;
                if fmap_rd_valid_i = '1' then
                    pool_en_o <= '1';
                    if p_rsp_cnt = 0 then
                        pool_first_o <= '1';
                    end if;
                end if;

            when ST_POOL_REQUANT_WB =>
                busy_o <= '1';
                requant_en_o <= '1';
                pool_we_o <= '1';
                address_i := pool_ch_cnt * POOL_PER_CHANNEL + pool_row_cnt * POOL_WIDTH + pool_col_cnt;
                pool_addr_o <= to_unsigned(address_i, pool_addr_o'length);

                -- Prefetch class-0 bias while writing the final pooled feature.
                if pool_ch_cnt = CONV_FILTERS - 1 and
                   pool_row_cnt = POOL_HEIGHT - 1 and
                   pool_col_cnt = POOL_WIDTH - 1 then
                    fc_b_re_o <= '1';
                    fc_b_addr_o <= to_unsigned(0, fc_b_addr_o'length);
                end if;

            when ST_FC_INIT =>
                busy_o <= '1';
                fc_mode_o <= '1';
                class_idx_o <= to_unsigned(cls_cnt, class_idx_o'length);
                if fc_b_valid_i = '1' then
                    load_bias_o <= '1';
                elsif fc_bias_prefetched = '0' then
                    -- Recovery path if a previous-state prefetch was absent.
                    fc_b_re_o <= '1';
                    fc_b_addr_o <= to_unsigned(cls_cnt, fc_b_addr_o'length);
                end if;

            when ST_FC_MAC =>
                busy_o <= '1';
                fc_mode_o <= '1';
                if feat_issue_cnt < FC_INPUTS then
                    address_i := feat_issue_cnt;
                    pool_addr_o <= to_unsigned(address_i, pool_addr_o'length);
                    fc_w_addr_o <= to_unsigned(cls_cnt * FC_INPUTS + feat_issue_cnt,
                                                fc_w_addr_o'length);
                    pool_re_o <= '1';
                    fc_w_re_o <= '1';
                end if;
                if pool_rd_valid_i = '1' and fc_w_valid_i = '1' then
                    mac_en_o <= '1';
                end if;

            when ST_ARGMAX_STEP =>
                busy_o <= '1';
                argmax_en_o <= '1';
                class_idx_o <= to_unsigned(cls_cnt, class_idx_o'length);
                if cls_cnt < FC_CLASSES - 1 then
                    fc_b_re_o <= '1';
                    fc_b_addr_o <= to_unsigned(cls_cnt + 1, fc_b_addr_o'length);
                end if;

            when ST_DONE =>
                done_o <= '1';
                out_latch_en_o <= '1';

            when others =>
                null;
        end case;
    end process output_decode;

    --------------------------------------------------------------------------
    -- SEQUENTIAL FSM, IMAGE STATUS, AND COUNTER MANAGEMENT
    --------------------------------------------------------------------------
    controller_seq : process(clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                state_reg <= ST_IDLE;
                image_loaded <= '0';
                start_d <= '0';

                b_issue_cnt <= 0;
                b_rsp_cnt <= 0;
                k_issue_cnt <= 0;
                k_mac_cnt <= 0;
                row_cnt <= 0;
                col_cnt <= 0;
                ch_wb_cnt <= 0;
                p_issue_cnt <= 0;
                p_rsp_cnt <= 0;
                pool_ch_cnt <= 0;
                pool_row_cnt <= 0;
                pool_col_cnt <= 0;
                feat_issue_cnt <= 0;
                feat_mac_cnt <= 0;
                cls_cnt <= 0;
                fc_bias_prefetched <= '0';
            else
                start_d <= start_i;

                -- A new image invalidates the previous image. The loader's
                -- done pulse arrives after its last registered IMG_RAM write.
                if img_load_start_i = '1' then
                    image_loaded <= '0';
                elsif img_load_done_i = '1' then
                    image_loaded <= '1';
                end if;

                case state_reg is
                    when ST_IDLE =>
                        if image_loaded = '1' and start_rise = '1' then
                            state_reg <= ST_LOAD_CONV_BIAS;

                            b_issue_cnt <= 0;
                            b_rsp_cnt <= 0;
                            k_issue_cnt <= 0;
                            k_mac_cnt <= 0;
                            row_cnt <= 0;
                            col_cnt <= 0;
                            ch_wb_cnt <= 0;
                            p_issue_cnt <= 0;
                            p_rsp_cnt <= 0;
                            pool_ch_cnt <= 0;
                            pool_row_cnt <= 0;
                            pool_col_cnt <= 0;
                            feat_issue_cnt <= 0;
                            feat_mac_cnt <= 0;
                            cls_cnt <= 0;
                            fc_bias_prefetched <= '0';
                        end if;

                    when ST_LOAD_CONV_BIAS =>
                        if b_issue_cnt < CONV_FILTERS then
                            b_issue_cnt <= b_issue_cnt + 1;
                        end if;

                        if conv_b_valid_i = '1' then
                            if b_rsp_cnt = CONV_FILTERS - 1 then
                                b_rsp_cnt <= CONV_FILTERS;
                                state_reg <= ST_CONV_INIT;
                            elsif b_rsp_cnt < CONV_FILTERS - 1 then
                                b_rsp_cnt <= b_rsp_cnt + 1;
                            end if;
                        end if;

                    when ST_CONV_INIT =>
                        k_issue_cnt <= 0;
                        k_mac_cnt <= 0;
                        state_reg <= ST_CONV_MAC;

                    when ST_CONV_MAC =>
                        if k_issue_cnt < CONV_KERNEL_ELEMS then
                            k_issue_cnt <= k_issue_cnt + 1;
                        end if;

                        if img_rd_valid_i = '1' and conv_w_valid_i = '1' then
                            if k_mac_cnt = CONV_KERNEL_ELEMS - 1 then
                                k_mac_cnt <= CONV_KERNEL_ELEMS;
                                ch_wb_cnt <= 0;
                                state_reg <= ST_CONV_RELU_WB;
                            elsif k_mac_cnt < CONV_KERNEL_ELEMS - 1 then
                                k_mac_cnt <= k_mac_cnt + 1;
                            end if;
                        end if;

                    when ST_CONV_RELU_WB =>
                        if ch_wb_cnt < CONV_FILTERS - 1 then
                            ch_wb_cnt <= ch_wb_cnt + 1;
                        else
                            ch_wb_cnt <= 0;
                            if row_cnt = CONV_HEIGHT - 1 and col_cnt = CONV_WIDTH - 1 then
                                pool_ch_cnt <= 0;
                                pool_row_cnt <= 0;
                                pool_col_cnt <= 0;
                                p_issue_cnt <= 0;
                                p_rsp_cnt <= 0;
                                state_reg <= ST_POOL_FETCH;
                            else
                                if col_cnt = CONV_WIDTH - 1 then
                                    col_cnt <= 0;
                                    row_cnt <= row_cnt + 1;
                                else
                                    col_cnt <= col_cnt + 1;
                                end if;
                                state_reg <= ST_CONV_INIT;
                            end if;
                        end if;

                    when ST_POOL_FETCH =>
                        if p_issue_cnt < 4 then
                            p_issue_cnt <= p_issue_cnt + 1;
                        end if;

                        if fmap_rd_valid_i = '1' then
                            if p_rsp_cnt = 3 then
                                p_rsp_cnt <= 4;
                                state_reg <= ST_POOL_REQUANT_WB;
                            elsif p_rsp_cnt < 3 then
                                p_rsp_cnt <= p_rsp_cnt + 1;
                            end if;
                        end if;

                    when ST_POOL_REQUANT_WB =>
                        p_issue_cnt <= 0;
                        p_rsp_cnt <= 0;

                        if pool_ch_cnt = CONV_FILTERS - 1 and
                           pool_row_cnt = POOL_HEIGHT - 1 and
                           pool_col_cnt = POOL_WIDTH - 1 then
                            -- Class-0 bias request is issued in this state.
                            fc_bias_prefetched <= '1';
                            cls_cnt <= 0;
                            feat_issue_cnt <= 0;
                            feat_mac_cnt <= 0;
                            state_reg <= ST_FC_INIT;
                        else
                            if pool_col_cnt = POOL_WIDTH - 1 then
                                pool_col_cnt <= 0;
                                if pool_row_cnt = POOL_HEIGHT - 1 then
                                    pool_row_cnt <= 0;
                                    pool_ch_cnt <= pool_ch_cnt + 1;
                                else
                                    pool_row_cnt <= pool_row_cnt + 1;
                                end if;
                            else
                                pool_col_cnt <= pool_col_cnt + 1;
                            end if;
                            state_reg <= ST_POOL_FETCH;
                        end if;

                    when ST_FC_INIT =>
                        if fc_b_valid_i = '1' then
                            fc_bias_prefetched <= '0';
                            feat_issue_cnt <= 0;
                            feat_mac_cnt <= 0;
                            state_reg <= ST_FC_MAC;
                        elsif fc_bias_prefetched = '0' then
                            -- The fallback request is issued on this edge.
                            fc_bias_prefetched <= '1';
                        end if;

                    when ST_FC_MAC =>
                        if feat_issue_cnt < FC_INPUTS then
                            feat_issue_cnt <= feat_issue_cnt + 1;
                        end if;

                        if pool_rd_valid_i = '1' and fc_w_valid_i = '1' then
                            if feat_mac_cnt = FC_INPUTS - 1 then
                                feat_mac_cnt <= FC_INPUTS;
                                state_reg <= ST_ARGMAX_STEP;
                            elsif feat_mac_cnt < FC_INPUTS - 1 then
                                feat_mac_cnt <= feat_mac_cnt + 1;
                            end if;
                        end if;

                    when ST_ARGMAX_STEP =>
                        if cls_cnt < FC_CLASSES - 1 then
                            -- The next class bias is prefetched concurrently.
                            fc_bias_prefetched <= '1';
                            cls_cnt <= cls_cnt + 1;
                            state_reg <= ST_FC_INIT;
                        else
                            state_reg <= ST_DONE;
                        end if;

                    when ST_DONE =>
                        state_reg <= ST_IDLE;

                    when others =>
                        state_reg <= ST_IDLE;
                end case;
            end if;
        end if;
    end process controller_seq;

end architecture rtl;
