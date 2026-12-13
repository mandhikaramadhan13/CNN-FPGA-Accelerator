
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity maxpool_2x2 is

    port (

        ------------------------------------------------------------
        -- SYSTEM INTERFACE
        ------------------------------------------------------------
        clk : in std_logic;

        rst_n : in std_logic;


        ------------------------------------------------------------
        -- POOLING CONTROL
        ------------------------------------------------------------
        pool_en_i : in std_logic;

        pool_first_i : in std_logic;


        ------------------------------------------------------------
        -- INPUT DATA FROM FMAP_RAM
        ------------------------------------------------------------
        pool_data_i : in fmap_t;


        ------------------------------------------------------------
        -- MAXIMUM VALUE OUTPUT
        ------------------------------------------------------------
        pool_max_o : out fmap_t

    );

end entity maxpool_2x2;


architecture rtl of maxpool_2x2 is


    ------------------------------------------------------------
    -- MAXIMUM VALUE REGISTER
    ------------------------------------------------------------
    signal pool_max_reg : fmap_t :=
        (others => '0');


begin


    ------------------------------------------------------------
    -- SEQUENTIAL MAX POOLING COMPARATOR
    ------------------------------------------------------------
    process(clk)

    begin

        if rising_edge(clk) then


            --------------------------------------------------------
            -- SYNCHRONOUS ACTIVE-LOW RESET
            --------------------------------------------------------
            if rst_n = '0' then

                pool_max_reg <= (others => '0');


            --------------------------------------------------------
            -- PROCESS VALID POOLING DATA
            --------------------------------------------------------
            elsif pool_en_i = '1' then


                ----------------------------------------------------
                -- FIRST ELEMENT OF A NEW 2x2 WINDOW
                ----------------------------------------------------
                if pool_first_i = '1' then

                    pool_max_reg <= pool_data_i;


                ----------------------------------------------------
                -- COMPARE WITH CURRENT MAXIMUM
                ----------------------------------------------------
                elsif pool_data_i > pool_max_reg then

                    pool_max_reg <= pool_data_i;

                end if;

            end if;

        end if;

    end process;


    ------------------------------------------------------------
    -- OUTPUT ASSIGNMENT
    ------------------------------------------------------------
    pool_max_o <= pool_max_reg;


end architecture rtl;
