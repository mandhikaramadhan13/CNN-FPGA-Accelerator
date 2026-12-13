
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_requantizer is
end entity tb_requantizer;


architecture sim of tb_requantizer is


    ------------------------------------------------------------
    -- REQUANTIZER INPUT
    ------------------------------------------------------------
    signal requant_en_i : std_logic := '0';

    signal pool_max_i : fmap_t := (others => '0');


    ------------------------------------------------------------
    -- REQUANTIZER OUTPUT
    ------------------------------------------------------------
    signal requant_data_o : pixel_t;


begin


    ------------------------------------------------------------
    -- DUT
    ------------------------------------------------------------
    DUT: entity work.requantizer

        port map (

            requant_en_i => requant_en_i,

            pool_max_i => pool_max_i,

            requant_data_o => requant_data_o

        );


    ------------------------------------------------------------
    -- TEST PROCESS
    ------------------------------------------------------------
    stimulus: process

    begin


        --------------------------------------------------------
        -- TEST 1: REQUANTIZATION DISABLED
        --------------------------------------------------------
        report "TEST 1: Requantization disabled";

        requant_en_i <= '0';

        pool_max_i <= to_signed(10000, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(0, PIXEL_WIDTH)

            report "FAIL: Disabled output is not zero"

            severity failure;


        report "PASS: Disabled output = 0";


        --------------------------------------------------------
        -- TEST 2: NEGATIVE INPUT
        --------------------------------------------------------
        report "TEST 2: Negative input clipping";

        requant_en_i <= '1';

        pool_max_i <= to_signed(-100, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(0, PIXEL_WIDTH)

            report "FAIL: Negative input clipping incorrect"

            severity failure;


        report "PASS: Negative input = 0";


        --------------------------------------------------------
        -- TEST 3: ZERO INPUT
        --------------------------------------------------------
        report "TEST 3: Zero input";

        pool_max_i <= to_signed(0, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(0, PIXEL_WIDTH)

            report "FAIL: Zero input incorrect"

            severity failure;


        report "PASS: Zero input = 0";


        --------------------------------------------------------
        -- TEST 4: SMALL POSITIVE INPUT
        --------------------------------------------------------
        report "TEST 4: Small positive input";

        pool_max_i <= to_signed(1, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(0, PIXEL_WIDTH)

            report "FAIL: Small positive input incorrect"

            severity failure;


        report "PASS: Input 1 = 0";


        --------------------------------------------------------
        -- TEST 5: ROUNDING BOUNDARY 167 / 168
        --------------------------------------------------------
        report "TEST 5: First rounding boundary";

        pool_max_i <= to_signed(167, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(0, PIXEL_WIDTH)

            report "FAIL: Input 167 incorrect"

            severity failure;


        pool_max_i <= to_signed(168, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(1, PIXEL_WIDTH)

            report "FAIL: Input 168 incorrect"

            severity failure;


        report "PASS: 167 -> 0, 168 -> 1";


        --------------------------------------------------------
        -- TEST 6: SECOND ROUNDING BOUNDARY 503 / 504
        --------------------------------------------------------
        report "TEST 6: Second rounding boundary";

        pool_max_i <= to_signed(503, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(1, PIXEL_WIDTH)

            report "FAIL: Input 503 incorrect"

            severity failure;


        pool_max_i <= to_signed(504, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(2, PIXEL_WIDTH)

            report "FAIL: Input 504 incorrect"

            severity failure;


        report "PASS: 503 -> 1, 504 -> 2";


        --------------------------------------------------------
        -- TEST 7: NORMAL REQUANTIZATION
        --------------------------------------------------------
        report "TEST 7: Normal requantization";

        pool_max_i <= to_signed(1000, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(3, PIXEL_WIDTH)

            report "FAIL: Input 1000 incorrect"

            severity failure;


        pool_max_i <= to_signed(10000, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(30, PIXEL_WIDTH)

            report "FAIL: Input 10000 incorrect"

            severity failure;


        report "PASS: Normal requantization results";


        --------------------------------------------------------
        -- TEST 8: UPPER SATURATION
        --------------------------------------------------------
        report "TEST 8: Upper saturation";

        pool_max_i <= to_signed(85000, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(253, PIXEL_WIDTH)

            report "FAIL: Input 85000 incorrect"

            severity failure;


        pool_max_i <= to_signed(85500, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(255, PIXEL_WIDTH)

            report "FAIL: Input 85500 saturation incorrect"

            severity failure;


        pool_max_i <= to_signed(100000, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(255, PIXEL_WIDTH)

            report "FAIL: Upper clipping incorrect"

            severity failure;


        report "PASS: Upper saturation at 255";


        --------------------------------------------------------
        -- TEST 9: MAXIMUM SIGNED INPUT
        --------------------------------------------------------
        report "TEST 9: Maximum signed input";

        pool_max_i <= to_signed(2147483647, ACC_WIDTH);

        wait for 1 ns;


        assert requant_data_o = to_unsigned(255, PIXEL_WIDTH)

            report "FAIL: INT32_MAX saturation incorrect"

            severity failure;


        report "PASS: INT32_MAX clipped to 255";


        --------------------------------------------------------
        -- ALL TESTS COMPLETED
        --------------------------------------------------------
        report "====================================";

        report "SUCCESS: REQUANTIZER VERIFICATION PASSED!";

        report "====================================";


        wait;


    end process;


end architecture sim;
