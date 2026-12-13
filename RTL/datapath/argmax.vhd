
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity argmax is
    port (
        -- System interface
        clk             : in  std_logic;
        rst_n           : in  std_logic;

        -- Independent Argmax controls from cnn_controller
        argmax_init_i   : in  std_logic;
        argmax_en_i     : in  std_logic;

        -- Current FC result and class index
        current_logit_i : in  logit_t;
        class_idx_i     : in  fc_bias_addr_t;

        -- Best result
        best_class_o    : out std_logic_vector(3 downto 0);
        max_logit_o     : out logit_t
    );
end entity argmax;

architecture rtl of argmax is
    constant LOGIT_MIN : logit_t := x"80000000";

    signal max_logit_reg  : logit_t := LOGIT_MIN;
    signal best_class_reg : fc_bias_addr_t := (others => '0');
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                max_logit_reg  <= LOGIT_MIN;
                best_class_reg <= (others => '0');

            elsif argmax_init_i = '1' then
                -- Initialize once at the beginning of a new inference.
                -- This control is independent of the MAC PE accumulator.
                max_logit_reg  <= LOGIT_MIN;
                best_class_reg <= (others => '0');

            elsif argmax_en_i = '1' then
                -- Only valid digit classes 0..9 may update Argmax.
                if to_integer(class_idx_i) < FC_CLASSES then
                    if current_logit_i > max_logit_reg then
                        max_logit_reg  <= current_logit_i;
                        best_class_reg <= class_idx_i;
                    end if;
                end if;
            end if;
        end if;
    end process;

    best_class_o <= std_logic_vector(best_class_reg);
    max_logit_o  <= max_logit_reg;
end architecture rtl;
