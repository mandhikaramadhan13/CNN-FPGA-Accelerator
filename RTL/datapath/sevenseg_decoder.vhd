
library ieee;
use ieee.std_logic_1164.all;

entity sevenseg_decoder is
    port (
        best_class_i : in  std_logic_vector(3 downto 0);
        hex0_o       : out std_logic_vector(6 downto 0)
    );
end entity sevenseg_decoder;

architecture rtl of sevenseg_decoder is
begin
    process(best_class_i)
    begin
        case best_class_i is
            when "0000" => hex0_o <= "1000000"; -- 0
            when "0001" => hex0_o <= "1111001"; -- 1
            when "0010" => hex0_o <= "0100100"; -- 2
            when "0011" => hex0_o <= "0110000"; -- 3
            when "0100" => hex0_o <= "0011001"; -- 4
            when "0101" => hex0_o <= "0010010"; -- 5
            when "0110" => hex0_o <= "0000010"; -- 6
            when "0111" => hex0_o <= "1111000"; -- 7
            when "1000" => hex0_o <= "0000000"; -- 8
            when "1001" => hex0_o <= "0010000"; -- 9
            when others => hex0_o <= "1111111"; -- blank for invalid BCD
        end case;
    end process;
end architecture rtl;
