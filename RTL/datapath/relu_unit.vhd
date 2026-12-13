
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity relu_unit is

    port (

        ------------------------------------------------------------
        -- RELU ENABLE
        ------------------------------------------------------------
        relu_en_i : in std_logic;


        ------------------------------------------------------------
        -- FOUR ACCUMULATOR INPUTS
        ------------------------------------------------------------
        acc_array_i :
            in acc_array_t(0 to CONV_FILTERS - 1);


        ------------------------------------------------------------
        -- FOUR RELU OUTPUTS
        ------------------------------------------------------------
        relu_array_o :
            out fmap_array_t(0 to CONV_FILTERS - 1)

    );

end entity relu_unit;


architecture rtl of relu_unit is

begin


    ------------------------------------------------------------
    -- FOUR PARALLEL RELU UNITS
    ------------------------------------------------------------
    RELU_GEN: for i in 0 to CONV_FILTERS - 1 generate

    begin

        --------------------------------------------------------
        -- COMBINATIONAL RELU OPERATION
        --------------------------------------------------------
        process(relu_en_i, acc_array_i(i))

        begin

            if relu_en_i = '1' then

                ------------------------------------------------
                -- NEGATIVE INPUT
                ------------------------------------------------
                if acc_array_i(i)(ACC_WIDTH - 1) = '1' then

                    relu_array_o(i) <= (others => '0');


                ------------------------------------------------
                -- ZERO OR POSITIVE INPUT
                ------------------------------------------------
                else

                    relu_array_o(i) <=
                        resize(acc_array_i(i), FMAP_WIDTH);

                end if;


            ----------------------------------------------------
            -- RELU DISABLED
            ----------------------------------------------------
            else

                relu_array_o(i) <= (others => '0');

            end if;

        end process;

    end generate RELU_GEN;


end architecture rtl;
