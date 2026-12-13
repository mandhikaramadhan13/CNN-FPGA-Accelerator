
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity cnn_top is
    generic (
        G_UART_CLKS_PER_BIT : positive := UART_CLKS_PER_BIT;
        G_DEBOUNCE_CYCLES   : positive := 500000
    );
    port (
        CLOCK_50 : in std_logic;
        KEY      : in std_logic_vector(3 downto 0);
        UART_RXD : in std_logic;
        LEDR     : out std_logic_vector(9 downto 0);
        HEX0     : out std_logic_vector(6 downto 0)
    );
end entity cnn_top;

architecture structural of cnn_top is
    signal rst_n : std_logic;

    -- Debounced start button
    signal key1_meta       : std_logic := '1';
    signal key1_sync       : std_logic := '1';
    signal key1_stable_n   : std_logic := '1';
    signal debounce_count : integer range 0 to G_DEBOUNCE_CYCLES - 1 := 0;
    signal start_pulse_reg : std_logic := '0';

    signal reset_meta_n : std_logic := '0';
    signal reset_sync_n : std_logic := '0';

    -- UART RX / Image Loader
    signal uart_data  : std_logic_vector(7 downto 0);
    signal uart_valid : std_logic;
    signal uart_ready : std_logic;

    signal img_we       : std_logic;
    signal img_wr_addr : img_addr_t;
    signal img_wr_data : pixel_t;
    signal img_load_start : std_logic;
    signal img_load_done  : std_logic;
    signal image_accept_enable : std_logic;

    -- Controller status
    signal ready_status : std_logic;
    signal busy_status  : std_logic;
    signal done_status  : std_logic;

    -- Controller memory interfaces
    signal img_addr : img_addr_t;
    signal img_re   : std_logic;

    signal conv_w_addr : conv_weight_addr_t;
    signal conv_w_re   : std_logic;

    signal conv_b_addr : conv_bias_addr_t;
    signal conv_b_re   : std_logic;

    signal fmap_addr : fmap_addr_t;
    signal fmap_we   : std_logic;
    signal fmap_re   : std_logic;

    signal pool_addr : pool_addr_t;
    signal pool_we   : std_logic;
    signal pool_re   : std_logic;

    signal fc_w_addr : fc_weight_addr_t;
    signal fc_w_re   : std_logic;

    signal fc_b_addr : fc_bias_addr_t;
    signal fc_b_re   : std_logic;

    -- Memory data and valid outputs
    signal img_rd_data  : pixel_t;
    signal img_rd_valid : std_logic;

    signal conv_w_data  : std_logic_vector(31 downto 0);
    signal conv_w_valid : std_logic;

    signal conv_b_data  : bias_t;
    signal conv_b_valid : std_logic;

    signal fmap_rd_data  : fmap_t;
    signal fmap_rd_valid : std_logic;

    signal pool_rd_data  : pool_t;
    signal pool_rd_valid : std_logic;

    signal fc_w_data  : weight_t;
    signal fc_w_valid : std_logic;

    signal fc_b_data  : bias_t;
    signal fc_b_valid : std_logic;

    -- Controller -> datapath controls
    signal bias_load_en : std_logic;
    signal bias_idx     : conv_bias_addr_t;

    signal clr_acc      : std_logic;
    signal argmax_init  : std_logic;
    signal load_bias    : std_logic;
    signal mac_en       : std_logic;
    signal fc_mode      : std_logic;

    signal ch_sel       : unsigned(1 downto 0);
    signal relu_en      : std_logic;
    signal pool_en      : std_logic;
    signal pool_first   : std_logic;
    signal requant_en   : std_logic;

    signal argmax_en    : std_logic;
    signal class_idx    : fc_bias_addr_t;
    signal out_latch_en : std_logic;

    -- Datapath -> memory/output
    signal fmap_wr_data : fmap_t;
    signal pool_wr_data : pool_t;

    signal pe_acc_array : acc_array_t(0 to CONV_FILTERS - 1);
    signal pool_max     : fmap_t;
    signal current_logit : logit_t;
    signal best_class    : std_logic_vector(3 downto 0);
    signal max_logit     : logit_t;
    signal display_class : std_logic_vector(3 downto 0);

begin
    ------------------------------------------------------------------
    -- RESET SYNCHRONIZER
    ------------------------------------------------------------------

    reset_synchronizer : process(CLOCK_50, KEY(3))
    begin
        if KEY(3) = '0' then
            reset_meta_n <= '0';
            reset_sync_n <= '0';

        elsif rising_edge(CLOCK_50) then
            reset_meta_n <= '1';
            reset_sync_n <= reset_meta_n;
        end if;
    end process;

    rst_n <= reset_sync_n;

    --------------------------------------------------------------------------
    -- START BUTTON SYNCHRONIZER + DEBOUNCER
    -- DE1 pushbuttons are active-low. A single one-clock pulse is generated
    -- after KEY(1) has remained pressed for G_DEBOUNCE_CYCLES.
    --------------------------------------------------------------------------
    start_button_conditioner : process(CLOCK_50)
    begin
        if rising_edge(CLOCK_50) then
            start_pulse_reg <= '0';

            if rst_n = '0' then
                key1_meta <= '1';
                key1_sync <= '1';
                key1_stable_n <= '1';
                debounce_count <= 0;
            else
                key1_meta <= KEY(1);
                key1_sync <= key1_meta;

                if key1_sync = key1_stable_n then
                    debounce_count <= 0;
                else
                    if debounce_count = G_DEBOUNCE_CYCLES - 1 then
                        debounce_count <= 0;
                        key1_stable_n <= key1_sync;

                        -- Press event: active-low transition to zero.
                        if key1_sync = '0' then
                            start_pulse_reg <= '1';
                        end if;
                    else
                        debounce_count <= debounce_count + 1;
                    end if;
                end if;
            end if;
        end if;
    end process start_button_conditioner;

    --------------------------------------------------------------------------
    -- IMAGE ACCEPT POLICY
    -- UART receiver remains ready and drains bytes, but Image Loader accepts
    -- them only when the controller is not computing and not in S_DONE.
    --------------------------------------------------------------------------
    image_accept_enable <= '1'
    when rst_n = '1' and
         busy_status = '0' and
         done_status = '0'
    else '0';

    --------------------------------------------------------------------------
    -- UART RECEIVER
    --------------------------------------------------------------------------
    U_UART_RX : entity work.uart_rx
        generic map (
            G_CLKS_PER_BIT => G_UART_CLKS_PER_BIT
        )
        port map (
            clk       => CLOCK_50,
            rst_n     => rst_n,
            uart_rx_i => UART_RXD,
            rx_data_o => uart_data,
            rx_valid_o => uart_valid,
            rx_ready_i => uart_ready
        );

    --------------------------------------------------------------------------
    -- IMAGE LOADER
    --------------------------------------------------------------------------
    U_IMAGE_LOADER : entity work.image_loader
        port map (
            clk   => CLOCK_50,
            rst_n => rst_n,

            rx_data_i  => uart_data,
            rx_valid_i => uart_valid,
            rx_ready_o => uart_ready,
            accept_enable_i => image_accept_enable,

            img_we_o      => img_we,
            img_wr_addr_o => img_wr_addr,
            img_data_o    => img_wr_data,

            img_load_start_o => img_load_start,
            img_load_done_o  => img_load_done
        );

    --------------------------------------------------------------------------
    -- CNN CONTROLLER
    --------------------------------------------------------------------------
    U_CNN_CONTROLLER : entity work.cnn_controller
        port map (
            clk              => CLOCK_50,
            rst_n            => rst_n,
            start_i          => start_pulse_reg,
            img_load_start_i => img_load_start,
            img_load_done_i  => img_load_done,

            img_rd_valid_i  => img_rd_valid,
            conv_w_valid_i  => conv_w_valid,
            conv_b_valid_i  => conv_b_valid,
            fmap_rd_valid_i => fmap_rd_valid,
            pool_rd_valid_i => pool_rd_valid,
            fc_w_valid_i    => fc_w_valid,
            fc_b_valid_i    => fc_b_valid,

            ready_o => ready_status,
            busy_o  => busy_status,
            done_o  => done_status,

            img_addr_o => img_addr,
            img_re_o   => img_re,

            conv_w_addr_o => conv_w_addr,
            conv_w_re_o   => conv_w_re,

            conv_b_addr_o => conv_b_addr,
            conv_b_re_o   => conv_b_re,

            fmap_addr_o => fmap_addr,
            fmap_we_o   => fmap_we,
            fmap_re_o   => fmap_re,

            pool_addr_o => pool_addr,
            pool_we_o   => pool_we,
            pool_re_o   => pool_re,

            fc_w_addr_o => fc_w_addr,
            fc_w_re_o   => fc_w_re,

            fc_b_addr_o => fc_b_addr,
            fc_b_re_o   => fc_b_re,

            bias_load_en_o => bias_load_en,
            bias_idx_o     => bias_idx,

            clr_acc_o     => clr_acc,
            argmax_init_o => argmax_init,
            load_bias_o   => load_bias,
            mac_en_o      => mac_en,
            fc_mode_o     => fc_mode,

            ch_sel_o     => ch_sel,
            relu_en_o    => relu_en,
            pool_en_o    => pool_en,
            pool_first_o => pool_first,
            requant_en_o => requant_en,

            argmax_en_o    => argmax_en,
            class_idx_o    => class_idx,
            out_latch_en_o => out_latch_en
        );

    --------------------------------------------------------------------------
    -- MEMORY SUBSYSTEM
    --------------------------------------------------------------------------
    U_MEMORY_SUBSYSTEM : entity work.memory_subsystem
        port map (
            clk => CLOCK_50,

            img_we      => img_we,
            img_wr_addr => img_wr_addr,
            img_data    => img_wr_data,
            img_re      => img_re,
            img_rd_addr => img_addr,
            img_rd_data => img_rd_data,
            img_rd_valid => img_rd_valid,

            conv_w_re   => conv_w_re,
            conv_w_addr => conv_w_addr,
            conv_w_data => conv_w_data,
            conv_w_valid => conv_w_valid,

            conv_b_re   => conv_b_re,
            conv_b_addr => conv_b_addr,
            conv_b_data => conv_b_data,
            conv_b_valid => conv_b_valid,

            fmap_we       => fmap_we,
            fmap_re       => fmap_re,
            fmap_addr     => fmap_addr,
            fmap_wr_data  => fmap_wr_data,
            fmap_rd_data  => fmap_rd_data,
            fmap_rd_valid => fmap_rd_valid,

            pool_we       => pool_we,
            pool_re       => pool_re,
            pool_addr     => pool_addr,
            pool_wr_data  => pool_wr_data,
            pool_rd_data  => pool_rd_data,
            pool_rd_valid => pool_rd_valid,

            fc_w_re   => fc_w_re,
            fc_w_addr => fc_w_addr,
            fc_w_data => fc_w_data,
            fc_w_valid => fc_w_valid,

            fc_b_re   => fc_b_re,
            fc_b_addr => fc_b_addr,
            fc_b_data => fc_b_data,
            fc_b_valid => fc_b_valid
        );

    --------------------------------------------------------------------------
    -- CNN DATAPATH
    --------------------------------------------------------------------------
    U_CNN_DATAPATH : entity work.cnn_datapath
        port map (
            clk   => CLOCK_50,
            rst_n => rst_n,

            bias_load_en_i => bias_load_en,
            bias_idx_i     => bias_idx,
            conv_b_data_i  => conv_b_data,

            clr_acc_i   => clr_acc,
            load_bias_i => load_bias,
            mac_en_i    => mac_en,
            fc_mode_i   => fc_mode,

            img_rd_data_i => img_rd_data,
            conv_w_data_i => conv_w_data,

            relu_en_i => relu_en,
            ch_sel_i  => ch_sel,

            fmap_rd_data_i => fmap_rd_data,
            pool_en_i      => pool_en,
            pool_first_i   => pool_first,
            requant_en_i   => requant_en,

            pool_rd_data_i => pool_rd_data,
            fc_w_data_i    => fc_w_data,
            fc_b_data_i    => fc_b_data,

            argmax_init_i => argmax_init,
            argmax_en_i   => argmax_en,
            class_idx_i   => class_idx,

            out_latch_en_i => out_latch_en,

            fmap_wr_data_o => fmap_wr_data,
            pool_wr_data_o => pool_wr_data,

            pe_acc_array_o      => pe_acc_array,
            pool_max_o          => pool_max,
            current_logit_o     => current_logit,
            argmax_best_class_o => best_class,
            argmax_max_logit_o  => max_logit,
            display_class_o     => display_class,
            hex0_o              => HEX0
        );

    --------------------------------------------------------------------------
    -- BOARD STATUS LEDS
    --------------------------------------------------------------------------
    LEDR(0) <= image_accept_enable;
    LEDR(1) <= ready_status;
    LEDR(2) <= busy_status;
    LEDR(3) <= done_status;
    LEDR(9 downto 4) <= (others => '0');

end architecture structural;
