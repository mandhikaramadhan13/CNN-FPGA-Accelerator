
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity conv_weight_rom is
    port (
        -- System clock
        clk : in std_logic;

        -- ROM read interface
        conv_w_re   : in std_logic;
        conv_w_addr : in conv_weight_addr_t;

        -- ROM output
        conv_w_data  : out std_logic_vector(31 downto 0);
        conv_w_valid : out std_logic
    );
end entity conv_weight_rom;


architecture rtl of conv_weight_rom is

    ----------------------------------------------------------------
    -- ROM TYPE
    ----------------------------------------------------------------
    type conv_weight_rom_t is array (
        0 to CONV_KERNEL_ELEMS - 1
    ) of std_logic_vector(31 downto 0);


    ----------------------------------------------------------------
    -- CNN TRAINED WEIGHTS
    -- bits [7:0]   = Filter 0
    -- bits [15:8]  = Filter 1
    -- bits [23:16] = Filter 2
    -- bits [31:24] = Filter 3
    ----------------------------------------------------------------
    constant ROM_CONTENT : conv_weight_rom_t := (

        0 => x"2481BD28",
        1 => x"4ACEEE40",
        2 => x"E82730DB",

        3 => x"C7C12913",
        4 => x"4B284F35",
        5 => x"2E184622",

        6 => x"8E3A1004",
        7 => x"19512018",
        8 => x"42201234"

    );


    ----------------------------------------------------------------
    -- REGISTERED ROM OUTPUT
    ----------------------------------------------------------------
    signal rd_data_reg : std_logic_vector(31 downto 0)
        := (others => '0');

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


            if conv_w_re = '1' then

                rd_index := to_integer(conv_w_addr);


                ----------------------------------------------------
                -- VALID ADDRESS: 0 TO 8
                ----------------------------------------------------
                if rd_index < CONV_KERNEL_ELEMS then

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
    conv_w_data  <= rd_data_reg;
    conv_w_valid <= rd_valid_reg;


end architecture rtl;
