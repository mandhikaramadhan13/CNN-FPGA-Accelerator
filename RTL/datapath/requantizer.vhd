
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity requantizer is

    port (

        ------------------------------------------------------------
        -- REQUANTIZATION ENABLE
        ------------------------------------------------------------
        requant_en_i : in std_logic;


        ------------------------------------------------------------
        -- MAX POOLING INPUT
        -- Signed 32-bit
        ------------------------------------------------------------
        pool_max_i : in fmap_t;


        ------------------------------------------------------------
        -- REQUANTIZED OUTPUT
        -- Unsigned 8-bit
        ------------------------------------------------------------
        requant_data_o : out pixel_t

    );

end entity requantizer;


architecture rtl of requantizer is


    ------------------------------------------------------------
    -- QUANTIZATION PARAMETERS
    ------------------------------------------------------------
    constant REQUANT_MULTIPLIER : integer := 6399592;

    constant REQUANT_SHIFT : natural := 31;

    constant ROUNDING_OFFSET : integer := 1073741824;


begin


    ------------------------------------------------------------
    -- COMBINATIONAL INTEGER REQUANTIZATION
    ------------------------------------------------------------
    process(requant_en_i, pool_max_i)


        --------------------------------------------------------
        -- 64-BIT MULTIPLICATION RESULT
        --------------------------------------------------------
        variable product :
            signed(63 downto 0);


        --------------------------------------------------------
        -- PRODUCT AFTER ROUNDING
        --------------------------------------------------------
        variable rounded_product :
            signed(63 downto 0);


        --------------------------------------------------------
        -- RESULT AFTER ARITHMETIC RIGHT SHIFT
        --------------------------------------------------------
        variable shifted_value :
            signed(63 downto 0);


    begin


        --------------------------------------------------------
        -- REQUANTIZATION DISABLED
        --------------------------------------------------------
        if requant_en_i = '0' then

            requant_data_o <= (others => '0');


        --------------------------------------------------------
        -- REQUANTIZATION ENABLED
        --------------------------------------------------------
        else


            ----------------------------------------------------
            -- CLIP NEGATIVE INPUT
            --
            -- Pooling is normally after ReLU, so valid
            -- architectural input should be nonnegative.
            ----------------------------------------------------
            if pool_max_i <= to_signed(0, ACC_WIDTH) then

                requant_data_o <= (others => '0');


            else


                ------------------------------------------------
                -- STEP 1: MULTIPLICATION
                --
                -- signed int32 x signed int32
                -- produces signed int64
                ------------------------------------------------
                product :=

                    pool_max_i
                    *
                    to_signed(
                        REQUANT_MULTIPLIER,
                        ACC_WIDTH
                    );


                ------------------------------------------------
                -- STEP 2: ROUNDING
                --
                -- Add half LSB before shifting.
                ------------------------------------------------
                rounded_product :=

                    product
                    +
                    to_signed(
                        ROUNDING_OFFSET,
                        64
                    );


                ------------------------------------------------
                -- STEP 3: ARITHMETIC RIGHT SHIFT
                ------------------------------------------------
                shifted_value := shift_right(

                    rounded_product,

                    REQUANT_SHIFT

                );


                ------------------------------------------------
                -- STEP 4: SATURATION / CLIPPING
                ------------------------------------------------

                -- Lower boundary
                if shifted_value < to_signed(0, 64) then

                    requant_data_o <= (others => '0');


                -- Upper boundary
                elsif shifted_value > to_signed(255, 64) then

                    requant_data_o <=
                        to_unsigned(255, PIXEL_WIDTH);


                -- Valid range: 0 to 255
                else

                    requant_data_o <=
                        to_unsigned(
                            to_integer(shifted_value),
                            PIXEL_WIDTH
                        );

                end if;

            end if;

        end if;

    end process;


end architecture rtl;
