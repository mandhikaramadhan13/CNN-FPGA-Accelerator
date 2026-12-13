
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity cnn_datapath is
    port (
        ----------------------------------------------------------------------
        -- SYSTEM
        ----------------------------------------------------------------------
        clk   : in std_logic;
        rst_n : in std_logic;

        ----------------------------------------------------------------------
        -- CONV BIAS REGISTER LOAD
        ----------------------------------------------------------------------
        bias_load_en_i : in std_logic;
        bias_idx_i     : in conv_bias_addr_t;
        conv_b_data_i  : in bias_t;

        ----------------------------------------------------------------------
        -- SHARED FOUR-PE CONTROL
        ----------------------------------------------------------------------
        clr_acc_i   : in std_logic;
        load_bias_i : in std_logic;
        mac_en_i    : in std_logic;
        fc_mode_i   : in std_logic;

        ----------------------------------------------------------------------
        -- CONVOLUTION OPERANDS FROM MEMORY SUBSYSTEM
        ----------------------------------------------------------------------
        img_rd_data_i : in pixel_t;
        conv_w_data_i : in std_logic_vector(31 downto 0);

        ----------------------------------------------------------------------
        -- CONVOLUTION WRITE-BACK CONTROL
        ----------------------------------------------------------------------
        relu_en_i : in std_logic;
        ch_sel_i  : in unsigned(1 downto 0);

        ----------------------------------------------------------------------
        -- POOLING INPUT / CONTROL
        ----------------------------------------------------------------------
        fmap_rd_data_i : in fmap_t;
        pool_en_i      : in std_logic;
        pool_first_i   : in std_logic;
        requant_en_i   : in std_logic;

        ----------------------------------------------------------------------
        -- FC OPERANDS FROM MEMORY SUBSYSTEM
        ----------------------------------------------------------------------
        pool_rd_data_i : in pool_t;
        fc_w_data_i    : in weight_t;
        fc_b_data_i    : in bias_t;

        ----------------------------------------------------------------------
        -- ARGMAX CONTROL
        ----------------------------------------------------------------------
        argmax_init_i : in std_logic;
        argmax_en_i   : in std_logic;
        class_idx_i   : in fc_bias_addr_t;

        ----------------------------------------------------------------------
        -- CLASSIFICATION OUTPUT LATCH
        ----------------------------------------------------------------------
        out_latch_en_i : in std_logic;

        ----------------------------------------------------------------------
        -- DATA OUTPUTS TO MEMORY SUBSYSTEM / CONTROLLER / TOP LEVEL
        ----------------------------------------------------------------------
        fmap_wr_data_o : out fmap_t;
        pool_wr_data_o : out pool_t;

        -- Observation/status outputs useful for integration and verification.
        pe_acc_array_o       : out acc_array_t(0 to CONV_FILTERS - 1);
        pool_max_o           : out fmap_t;
        current_logit_o      : out logit_t;
        argmax_best_class_o  : out std_logic_vector(3 downto 0);
        argmax_max_logit_o   : out logit_t;
        display_class_o      : out std_logic_vector(3 downto 0);
        hex0_o               : out std_logic_vector(6 downto 0)
    );
end entity cnn_datapath;

architecture structural of cnn_datapath is

    -- Four convolution bias registers. These are loaded one at a time from
    -- CONV_BIAS_ROM, then feed PE0..PE3 during CONV mode.
    signal conv_bias_reg : acc_array_t(0 to CONV_FILTERS - 1) :=
        (others => (others => '0'));

    signal pe_acc_array : acc_array_t(0 to CONV_FILTERS - 1);
    signal relu_array   : fmap_array_t(0 to CONV_FILTERS - 1);
    signal selected_relu_data : fmap_t := (others => '0');

    signal pool_max_internal : fmap_t;
    signal requant_data      : pixel_t;

    signal current_logit_internal : logit_t;
    signal best_class_internal    : std_logic_vector(3 downto 0);
    signal max_logit_internal     : logit_t;

    signal display_class_reg : std_logic_vector(3 downto 0) := (others => '0');

    -- Indicates whether a valid classification result is available
    signal display_valid_reg : std_logic := '0';

    -- Internal seven-segment decoder output
    signal decoded_hex0 : std_logic_vector(6 downto 0);

begin

    --------------------------------------------------------------------------
    -- 1. FOUR CONVOLUTION BIAS REGISTERS
    --------------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                conv_bias_reg <= (others => (others => '0'));
            elsif bias_load_en_i = '1' then
                -- bias_idx_i is 2-bit and therefore addresses registers 0..3.
                conv_bias_reg(to_integer(bias_idx_i)) <= conv_b_data_i;
            end if;
        end if;
    end process;

    --------------------------------------------------------------------------
    -- 2. SHARED PHYSICAL MAC PE ARRAY
    --    CONV: four parallel PEs.
    --    FC  : reuse PE0; PE1..PE3 hold their accumulator values.
    --------------------------------------------------------------------------
    U_CONV_PE_ARRAY : entity work.conv_pe_array
        port map (
            clk             => clk,
            rst_n           => rst_n,
            clr_acc_i       => clr_acc_i,
            load_bias_i     => load_bias_i,
            mac_en_i        => mac_en_i,
            pixel_i         => img_rd_data_i,
            packed_weight_i => conv_w_data_i,
            bias_array_i    => conv_bias_reg,
            fc_mode_i       => fc_mode_i,
            fc_feature_i    => pool_rd_data_i,
            fc_weight_i     => fc_w_data_i,
            fc_bias_i       => fc_b_data_i,
            acc_array_o     => pe_acc_array
        );

    --------------------------------------------------------------------------
    -- 3. RELU AND FMAP WRITE-BACK DATA SELECTION
    --------------------------------------------------------------------------
    U_RELU : entity work.relu_unit
        port map (
            relu_en_i    => relu_en_i,
            acc_array_i  => pe_acc_array,
            relu_array_o => relu_array
        );

    process(ch_sel_i, relu_array)
    begin
        case to_integer(ch_sel_i) is
            when 0      => selected_relu_data <= relu_array(0);
            when 1      => selected_relu_data <= relu_array(1);
            when 2      => selected_relu_data <= relu_array(2);
            when 3      => selected_relu_data <= relu_array(3);
            when others => selected_relu_data <= (others => '0');
        end case;
    end process;

    fmap_wr_data_o <= selected_relu_data;

    --------------------------------------------------------------------------
    -- 4. MAX POOLING AND INTEGER REQUANTIZATION
    --------------------------------------------------------------------------
    U_MAXPOOL : entity work.maxpool_2x2
        port map (
            clk          => clk,
            rst_n        => rst_n,
            pool_en_i    => pool_en_i,
            pool_first_i => pool_first_i,
            pool_data_i  => fmap_rd_data_i,
            pool_max_o   => pool_max_internal
        );

    U_REQUANTIZER : entity work.requantizer
        port map (
            requant_en_i  => requant_en_i,
            pool_max_i    => pool_max_internal,
            requant_data_o => requant_data
        );

    pool_wr_data_o <= pool_t(requant_data);
    pool_max_o     <= pool_max_internal;

    --------------------------------------------------------------------------
    -- 5. FC CURRENT LOGIT FROM THE REUSED PHYSICAL PE0
    --------------------------------------------------------------------------
    current_logit_internal <= pe_acc_array(0);

    --------------------------------------------------------------------------
    -- 6. ARGMAX
    --------------------------------------------------------------------------
    U_ARGMAX : entity work.argmax
        port map (
            clk             => clk,
            rst_n           => rst_n,
            argmax_init_i   => argmax_init_i,
            argmax_en_i     => argmax_en_i,
            current_logit_i => current_logit_internal,
            class_idx_i     => class_idx_i,
            best_class_o    => best_class_internal,
            max_logit_o     => max_logit_internal
        );

    --------------------------------------------------------------------------
    -- 7. OUTPUT CLASS LATCH
    --------------------------------------------------------------------------

    process(clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                display_class_reg <= (others => '0');
                display_valid_reg <= '0';

            elsif out_latch_en_i = '1' then
                display_class_reg <= best_class_internal;
                display_valid_reg <= '1';
            end if;
        end if;
    end process;

    U_SEVENSEG : entity work.sevenseg_decoder
        port map (
            best_class_i => display_class_reg,
            hex0_o       => decoded_hex0
        );

    -- Active-low seven-segment:
    hex0_o <= decoded_hex0 when display_valid_reg = '1'
            else "1111111";

    --------------------------------------------------------------------------
    -- 8. STATUS / OBSERVATION OUTPUTS
    --------------------------------------------------------------------------
    pe_acc_array_o      <= pe_acc_array;
    current_logit_o     <= current_logit_internal;
    argmax_best_class_o <= best_class_internal;
    argmax_max_logit_o  <= max_logit_internal;
    display_class_o     <= display_class_reg;

end architecture structural;
