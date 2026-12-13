
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity fc_engine is
    port (
        -- System interface
        clk          : in  std_logic;
        rst_n        : in  std_logic;

        -- Accumulator control from cnn_controller
        clr_acc_i    : in  std_logic;
        load_bias_i  : in  std_logic;
        mac_en_i     : in  std_logic;

        -- Aligned FC operands
        feature_i    : in  pixel_t;  -- POOL_RAM data: unsigned 8-bit
        weight_i     : in  weight_t; -- FC_WEIGHT_ROM data: signed 8-bit
        bias_i       : in  bias_t;   -- FC_BIAS_ROM data: signed 32-bit

        -- Current class accumulator / logit
        logit_o      : out logit_t
    );
end entity fc_engine;

architecture structural of fc_engine is
    signal pe0_acc : acc_t;
begin

    -- One existing MAC PE is reused for the FC dot-product.
    U_FC_PE0 : entity work.mac_pe
        port map (
            clk         => clk,
            rst_n       => rst_n,
            clr_acc_i   => clr_acc_i,
            load_bias_i => load_bias_i,
            mac_en_i    => mac_en_i,
            pixel_i     => feature_i,
            weight_i    => weight_i,
            bias_i      => bias_i,
            acc_o       => pe0_acc
        );

    -- acc_t and logit_t are both signed 32-bit subtypes in cnn_pkg.
    logit_o <= pe0_acc;

end architecture structural;
