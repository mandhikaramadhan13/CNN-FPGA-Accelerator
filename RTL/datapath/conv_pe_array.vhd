
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity conv_pe_array is
    port (
        -- System interface
        clk : in std_logic;
        rst_n : in std_logic;

        -- Shared MAC control
        clr_acc_i   : in std_logic;
        load_bias_i : in std_logic;
        mac_en_i    : in std_logic;

        -- CONV operands
        pixel_i         : in pixel_t;
        packed_weight_i : in std_logic_vector(
            CONV_FILTERS * WEIGHT_WIDTH - 1 downto 0
        );
        bias_array_i : in acc_array_t(0 to CONV_FILTERS - 1);

        -- FC reuse path for physical PE0
        fc_mode_i    : in std_logic := '0';
        fc_feature_i : in pixel_t := (others => '0');
        fc_weight_i  : in weight_t := (others => '0');
        fc_bias_i    : in bias_t := (others => '0');

        -- Accumulators. During FC mode, acc_array_o(0) is the FC logit.
        acc_array_o : out acc_array_t(0 to CONV_FILTERS - 1)
    );
end entity conv_pe_array;

architecture structural of conv_pe_array is
    signal conv_weight_bus : weight_array_t(0 to CONV_FILTERS - 1);
    signal pe_pixel_bus    : pixel_array_t(0 to CONV_FILTERS - 1);
    signal pe_weight_bus   : weight_array_t(0 to CONV_FILTERS - 1);
    signal pe_bias_bus     : acc_array_t(0 to CONV_FILTERS - 1);

    signal pe_clr_acc      : std_logic_vector(0 to CONV_FILTERS - 1);
    signal pe_load_bias    : std_logic_vector(0 to CONV_FILTERS - 1);
    signal pe_mac_en       : std_logic_vector(0 to CONV_FILTERS - 1);
begin
    -- Unpack the four signed int8 convolution weights.
    UNPACK_WEIGHTS : for i in 0 to CONV_FILTERS - 1 generate
    begin
        conv_weight_bus(i) <= signed(
            packed_weight_i((i + 1) * WEIGHT_WIDTH - 1 downto i * WEIGHT_WIDTH)
        );
    end generate UNPACK_WEIGHTS;

    -- PE0 operand selection: convolution or FC.
    pe_pixel_bus(0)  <= fc_feature_i when fc_mode_i = '1' else pixel_i;
    pe_weight_bus(0) <= fc_weight_i  when fc_mode_i = '1' else conv_weight_bus(0);
    pe_bias_bus(0)   <= fc_bias_i    when fc_mode_i = '1' else bias_array_i(0);

    pe_clr_acc(0)   <= clr_acc_i;
    pe_load_bias(0) <= load_bias_i;
    pe_mac_en(0)    <= mac_en_i;

    -- PE1..PE3 are convolution-only.
    CONV_ONLY_PES : for i in 1 to CONV_FILTERS - 1 generate
    begin
        pe_pixel_bus(i)  <= pixel_i;
        pe_weight_bus(i) <= conv_weight_bus(i);
        pe_bias_bus(i)   <= bias_array_i(i);

        pe_clr_acc(i)   <= clr_acc_i   when fc_mode_i = '0' else '0';
        pe_load_bias(i) <= load_bias_i when fc_mode_i = '0' else '0';
        pe_mac_en(i)    <= mac_en_i    when fc_mode_i = '0' else '0';
    end generate CONV_ONLY_PES;

    PE_GEN : for i in 0 to CONV_FILTERS - 1 generate
    begin
        U_MAC_PE : entity work.mac_pe
            port map (
                clk         => clk,
                rst_n       => rst_n,
                clr_acc_i   => pe_clr_acc(i),
                load_bias_i => pe_load_bias(i),
                mac_en_i    => pe_mac_en(i),
                pixel_i     => pe_pixel_bus(i),
                weight_i    => pe_weight_bus(i),
                bias_i      => pe_bias_bus(i),
                acc_o       => acc_array_o(i)
            );
    end generate PE_GEN;
end architecture structural;
