
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity conv_bias_rom is
    port (
        -- System clock
        clk : in std_logic;

        -- ROM read interface
        conv_b_re   : in std_logic;
        conv_b_addr : in conv_bias_addr_t;

        -- ROM output
        conv_b_data  : out bias_t;
        conv_b_valid : out std_logic
    );
end entity conv_bias_rom;


architecture rtl of conv_bias_rom is

    ----------------------------------------------------------------
    -- ROM TYPE
    ----------------------------------------------------------------
    type conv_bias_rom_t is array (
        0 to CONV_FILTERS - 1
    ) of bias_t;


    ----------------------------------------------------------------
    -- TRAINED CNN BIASES
    -- Format: signed int32 (two's complement)
    ----------------------------------------------------------------
    constant ROM_CONTENT : conv_bias_rom_t := (

        0 => to_signed(-936, ACC_WIDTH),
        1 => to_signed(-96, ACC_WIDTH),
        2 => to_signed(7472, ACC_WIDTH),
        3 => to_signed(2320, ACC_WIDTH)

    );


    ----------------------------------------------------------------
    -- REGISTERED ROM OUTPUT
    ----------------------------------------------------------------
    signal rd_data_reg : bias_t :=
        (others => '0');

    signal rd_valid_reg : std_logic := '0';


begin

    ----------------------------------------------------------------
    -- SYNCHRONOUS ROM READ PROCESS
    ----------------------------------------------------------------
    process(clk)

        variable rd_index : integer;

    begin

        if rising_edge(clk) then

            -- Default: no valid output
            rd_valid_reg <= '0';


            if conv_b_re = '1' then

                rd_index := to_integer(conv_b_addr);


                ----------------------------------------------------
                -- VALID ADDRESS: 0 TO 3
                ----------------------------------------------------
                if rd_index < CONV_FILTERS then

                    rd_data_reg  <= ROM_CONTENT(rd_index);
                    rd_valid_reg <= '1';


                ----------------------------------------------------
                -- INVALID ADDRESS
                ----------------------------------------------------
                else

                    rd_data_reg <= (others => '0');
                    rd_valid_reg <= '0';

                end if;

            end if;

        end if;

    end process;


    ----------------------------------------------------------------
    -- OUTPUT ASSIGNMENT
    ----------------------------------------------------------------
    conv_b_data  <= rd_data_reg;
    conv_b_valid <= rd_valid_reg;


end architecture rtl;
