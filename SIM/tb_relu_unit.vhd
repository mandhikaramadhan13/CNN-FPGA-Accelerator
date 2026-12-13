
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_relu_unit is
end entity tb_relu_unit;


architecture sim of tb_relu_unit is


    ------------------------------------------------------------
    -- RELU CONTROL
    ------------------------------------------------------------
    signal relu_en_i : std_logic := '0';


    ------------------------------------------------------------
    -- FOUR ACCUMULATOR INPUTS
    ------------------------------------------------------------
    signal acc_array_i :
        acc_array_t(0 to CONV_FILTERS - 1)
        := (others => (others => '0'));


    ------------------------------------------------------------
    -- FOUR RELU OUTPUTS
    ------------------------------------------------------------
    signal relu_array_o :
        fmap_array_t(0 to CONV_FILTERS - 1);


begin


    ------------------------------------------------------------
    -- DUT: RELU UNIT
    ------------------------------------------------------------
    DUT: entity work.relu_unit

        port map (

            relu_en_i => relu_en_i,

            acc_array_i => acc_array_i,

            relu_array_o => relu_array_o

        );


    ------------------------------------------------------------
    -- TEST PROCESS
    ------------------------------------------------------------
    stimulus: process

    begin


        --------------------------------------------------------
        -- TEST 1: RELU DISABLED
        --------------------------------------------------------
        report "TEST 1: ReLU disabled";


        acc_array_i(0) <= to_signed(-536, ACC_WIDTH);

        acc_array_i(1) <= to_signed(-766, ACC_WIDTH);

        acc_array_i(2) <= to_signed(6202, ACC_WIDTH);

        acc_array_i(3) <= to_signed(2680, ACC_WIDTH);


        relu_en_i <= '0';

        wait for 10 ns;


        for i in 0 to CONV_FILTERS - 1 loop

            assert relu_array_o(i) = to_signed(0, FMAP_WIDTH)

                report "FAIL: ReLU disabled output incorrect"

                severity failure;

        end loop;


        report "PASS: All outputs zero when ReLU disabled";


        --------------------------------------------------------
        -- TEST 2: NEGATIVE AND POSITIVE INPUTS
        --------------------------------------------------------
        report "TEST 2: Negative and positive inputs";


        relu_en_i <= '1';

        wait for 10 ns;


        --------------------------------------------------------
        -- EXPECTED RESULTS:
        --
        -- PE0: max(0, -536)  = 0
        -- PE1: max(0, -766)  = 0
        -- PE2: max(0, 6202)  = 6202
        -- PE3: max(0, 2680)  = 2680
        --------------------------------------------------------
        assert relu_array_o(0) = to_signed(0, FMAP_WIDTH)

            report "FAIL: PE0 ReLU incorrect"

            severity failure;


        assert relu_array_o(1) = to_signed(0, FMAP_WIDTH)

            report "FAIL: PE1 ReLU incorrect"

            severity failure;


        assert relu_array_o(2) = to_signed(6202, FMAP_WIDTH)

            report "FAIL: PE2 ReLU incorrect"

            severity failure;


        assert relu_array_o(3) = to_signed(2680, FMAP_WIDTH)

            report "FAIL: PE3 ReLU incorrect"

            severity failure;


        report "PASS: Negative values clamped and positive values preserved";


        --------------------------------------------------------
        -- TEST 3: ZERO AND SMALL POSITIVE VALUES
        --------------------------------------------------------
        report "TEST 3: Zero and positive inputs";


        acc_array_i(0) <= to_signed(0, ACC_WIDTH);

        acc_array_i(1) <= to_signed(1, ACC_WIDTH);

        acc_array_i(2) <= to_signed(-1, ACC_WIDTH);

        acc_array_i(3) <= to_signed(100, ACC_WIDTH);


        wait for 10 ns;


        assert relu_array_o(0) = to_signed(0, FMAP_WIDTH)

            report "FAIL: Zero input incorrect"

            severity failure;


        assert relu_array_o(1) = to_signed(1, FMAP_WIDTH)

            report "FAIL: Positive one incorrect"

            severity failure;


        assert relu_array_o(2) = to_signed(0, FMAP_WIDTH)

            report "FAIL: Negative one incorrect"

            severity failure;


        assert relu_array_o(3) = to_signed(100, FMAP_WIDTH)

            report "FAIL: Positive 100 incorrect"

            severity failure;


        report "PASS: Zero and small positive values";


        --------------------------------------------------------
        -- TEST 4: EXTREME SIGNED VALUES
        --------------------------------------------------------
        report "TEST 4: Extreme signed values";


        acc_array_i(0) <= to_signed(-2147483647 - 1, ACC_WIDTH);

        acc_array_i(1) <= to_signed(2147483647, ACC_WIDTH);

        acc_array_i(2) <= to_signed(-1000000, ACC_WIDTH);

        acc_array_i(3) <= to_signed(1000000, ACC_WIDTH);


        wait for 10 ns;


        assert relu_array_o(0) = to_signed(0, FMAP_WIDTH)

            report "FAIL: Minimum signed value incorrect"

            severity failure;


        assert relu_array_o(1) = to_signed(2147483647, FMAP_WIDTH)

            report "FAIL: Maximum signed value incorrect"

            severity failure;


        assert relu_array_o(2) = to_signed(0, FMAP_WIDTH)

            report "FAIL: Large negative value incorrect"

            severity failure;


        assert relu_array_o(3) = to_signed(1000000, FMAP_WIDTH)

            report "FAIL: Large positive value incorrect"

            severity failure;


        report "PASS: Extreme signed values";


        --------------------------------------------------------
        -- ALL TESTS COMPLETED
        --------------------------------------------------------
        report "====================================";

        report "SUCCESS: RELU_UNIT VERIFICATION PASSED!";

        report "====================================";


        wait;

    end process;


end architecture sim;
