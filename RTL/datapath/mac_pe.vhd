
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity mac_pe is

    port (

        ------------------------------------------------------------
        -- SYSTEM INTERFACE
        ------------------------------------------------------------
        clk : in std_logic;

        rst_n : in std_logic;


        ------------------------------------------------------------
        -- ACCUMULATOR CONTROL
        ------------------------------------------------------------
        clr_acc_i : in std_logic;

        load_bias_i : in std_logic;


        ------------------------------------------------------------
        -- MAC CONTROL
        ------------------------------------------------------------
        mac_en_i : in std_logic;


        ------------------------------------------------------------
        -- DATA INPUT
        ------------------------------------------------------------
        pixel_i : in pixel_t;

        weight_i : in weight_t;

        bias_i : in bias_t;


        ------------------------------------------------------------
        -- ACCUMULATOR OUTPUT
        ------------------------------------------------------------
        acc_o : out acc_t

    );

end entity mac_pe;


architecture rtl of mac_pe is


    ----------------------------------------------------------------
    -- ACCUMULATOR REGISTER
    ----------------------------------------------------------------
    signal acc_reg : acc_t := (others => '0');


begin


    ----------------------------------------------------------------
    -- MAC PROCESS
    --
    -- Priority:
    -- 1. Reset
    -- 2. Clear accumulator
    -- 3. Load bias
    -- 4. Multiply-accumulate
    ----------------------------------------------------------------
    process(clk)

        ------------------------------------------------------------
        -- Extend unsigned 8-bit pixel into signed 9-bit
        ------------------------------------------------------------
        variable pixel_signed :
            signed(PIXEL_WIDTH downto 0);


        ------------------------------------------------------------
        -- Signed multiplication result
        -- 9-bit x 8-bit = 17-bit
        ------------------------------------------------------------
        variable product :
            signed(PIXEL_WIDTH + WEIGHT_WIDTH downto 0);

    begin

        if rising_edge(clk) then


            --------------------------------------------------------
            -- 1. SYNCHRONOUS ACTIVE-LOW RESET
            --------------------------------------------------------
            if rst_n = '0' then

                acc_reg <= (others => '0');


            --------------------------------------------------------
            -- 2. CLEAR ACCUMULATOR
            --------------------------------------------------------
            elsif clr_acc_i = '1' then

                acc_reg <= (others => '0');


            --------------------------------------------------------
            -- 3. LOAD BIAS INTO ACCUMULATOR
            --------------------------------------------------------
            elsif load_bias_i = '1' then

                acc_reg <= bias_i;


            --------------------------------------------------------
            -- 4. MULTIPLY ACCUMULATE
            --------------------------------------------------------
            elsif mac_en_i = '1' then


                ----------------------------------------------------
                -- Convert unsigned pixel to positive signed value
                ----------------------------------------------------
                pixel_signed :=
                    signed('0' & std_logic_vector(pixel_i));


                ----------------------------------------------------
                -- Signed multiplication
                ----------------------------------------------------
                product := pixel_signed * weight_i;


                ----------------------------------------------------
                -- Extend product to 32-bit and accumulate
                ----------------------------------------------------
                acc_reg <=
                    acc_reg + resize(product, ACC_WIDTH);

            end if;

        end if;

    end process;


    ----------------------------------------------------------------
    -- OUTPUT ASSIGNMENT
    ----------------------------------------------------------------
    acc_o <= acc_reg;


end architecture rtl;
