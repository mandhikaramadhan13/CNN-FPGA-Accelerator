
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_conv_pe_array is
end entity tb_conv_pe_array;


architecture sim of tb_conv_pe_array is


    ------------------------------------------------------------
    -- CLOCK AND RESET
    ------------------------------------------------------------
    signal clk : std_logic := '0';

    signal rst_n : std_logic := '0';


    ------------------------------------------------------------
    -- MAC CONTROL
    ------------------------------------------------------------
    signal clr_acc_i : std_logic := '0';

    signal load_bias_i : std_logic := '0';

    signal mac_en_i : std_logic := '0';


    ------------------------------------------------------------
    -- SHARED PIXEL INPUT
    ------------------------------------------------------------
    signal pixel_i : pixel_t := (others => '0');


    ------------------------------------------------------------
    -- PACKED WEIGHT INPUT
    ------------------------------------------------------------
    signal packed_weight_i :
        std_logic_vector(
            CONV_FILTERS * WEIGHT_WIDTH - 1 downto 0
        ) := (others => '0');


    ------------------------------------------------------------
    -- FOUR BIAS INPUTS
    ------------------------------------------------------------
    signal bias_array_i :
        acc_array_t(0 to CONV_FILTERS - 1)
        := (others => (others => '0'));


    ------------------------------------------------------------
    -- FOUR ACCUMULATOR OUTPUTS
    ------------------------------------------------------------
    signal acc_array_o :
        acc_array_t(0 to CONV_FILTERS - 1);


begin


    ------------------------------------------------------------
    -- CLOCK GENERATOR
    -- 50 MHz = 20 ns period
    ------------------------------------------------------------
    clk <= not clk after 10 ns;


    ------------------------------------------------------------
    -- DUT: CONVOLUTION PE ARRAY
    ------------------------------------------------------------
    DUT: entity work.conv_pe_array

        port map (

            clk => clk,

            rst_n => rst_n,

            clr_acc_i => clr_acc_i,

            load_bias_i => load_bias_i,

            mac_en_i => mac_en_i,

            pixel_i => pixel_i,

            packed_weight_i => packed_weight_i,

            bias_array_i => bias_array_i,

            acc_array_o => acc_array_o

        );


    ------------------------------------------------------------
    -- TEST PROCESS
    ------------------------------------------------------------
    stimulus: process

    begin


        --------------------------------------------------------
        -- TEST 1: INITIAL RESET
        --------------------------------------------------------
        report "====================================";

        report "TEST 1: Initial reset";

        rst_n <= '0';

        wait until rising_edge(clk);

        wait for 1 ns;


        for i in 0 to CONV_FILTERS - 1 loop

            assert acc_array_o(i) = to_signed(0, ACC_WIDTH)

                report "FAIL: PE reset incorrect"

                severity failure;

        end loop;


        report "PASS: All four PE accumulators reset";


        --------------------------------------------------------
        -- TEST 2: LOAD FOUR DIFFERENT BIASES
        --------------------------------------------------------
        report "TEST 2: Load four convolution biases";

        wait until falling_edge(clk);

        rst_n <= '1';

        load_bias_i <= '1';

        bias_array_i(0) <= to_signed(-936, ACC_WIDTH);

        bias_array_i(1) <= to_signed(-96, ACC_WIDTH);

        bias_array_i(2) <= to_signed(7472, ACC_WIDTH);

        bias_array_i(3) <= to_signed(2320, ACC_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        assert acc_array_o(0) = to_signed(-936, ACC_WIDTH)

            report "FAIL: PE0 bias incorrect"

            severity failure;


        assert acc_array_o(1) = to_signed(-96, ACC_WIDTH)

            report "FAIL: PE1 bias incorrect"

            severity failure;


        assert acc_array_o(2) = to_signed(7472, ACC_WIDTH)

            report "FAIL: PE2 bias incorrect"

            severity failure;


        assert acc_array_o(3) = to_signed(2320, ACC_WIDTH)

            report "FAIL: PE3 bias incorrect"

            severity failure;


        report "PASS: Four different biases loaded";


        --------------------------------------------------------
        -- TEST 3: FIRST PACKED WEIGHT WORD
        --
        -- ROM word = x"2481BD28"
        --
        -- PE0 = 0x28 =  40
        -- PE1 = 0xBD = -67
        -- PE2 = 0x81 = -127
        -- PE3 = 0x24 =  36
        --
        -- Shared pixel = 10
        --------------------------------------------------------
        report "TEST 3: First packed weight word";

        wait until falling_edge(clk);

        load_bias_i <= '0';

        mac_en_i <= '1';

        pixel_i <= to_unsigned(10, PIXEL_WIDTH);

        packed_weight_i <= x"2481BD28";


        wait until rising_edge(clk);

        wait for 1 ns;


        --------------------------------------------------------
        -- EXPECTED RESULTS:
        --
        -- PE0 = -936 + (10 * 40) = -536
        -- PE1 =  -96 + (10 * -67) = -766
        -- PE2 = 7472 + (10 * -127) = 6202
        -- PE3 = 2320 + (10 * 36) = 2680
        --------------------------------------------------------
        assert acc_array_o(0) = to_signed(-536, ACC_WIDTH)

            report "FAIL: PE0 packed weight incorrect"

            severity failure;


        assert acc_array_o(1) = to_signed(-766, ACC_WIDTH)

            report "FAIL: PE1 packed weight incorrect"

            severity failure;


        assert acc_array_o(2) = to_signed(6202, ACC_WIDTH)

            report "FAIL: PE2 packed weight incorrect"

            severity failure;


        assert acc_array_o(3) = to_signed(2680, ACC_WIDTH)

            report "FAIL: PE3 packed weight incorrect"

            severity failure;


        report "PASS: First packed word processed correctly";


        --------------------------------------------------------
        -- TEST 4: SECOND PACKED WEIGHT WORD
        --
        -- ROM word = x"4ACEEE40"
        --
        -- PE0 = 0x40 =  64
        -- PE1 = 0xEE = -18
        -- PE2 = 0xCE = -50
        -- PE3 = 0x4A =  74
        --
        -- Shared pixel = 2
        --------------------------------------------------------
        report "TEST 4: Second packed weight word";

        wait until falling_edge(clk);

        pixel_i <= to_unsigned(2, PIXEL_WIDTH);

        packed_weight_i <= x"4ACEEE40";


        wait until rising_edge(clk);

        wait for 1 ns;


        --------------------------------------------------------
        -- EXPECTED RESULTS:
        --
        -- PE0 = -536 + (2 * 64) = -408
        -- PE1 = -766 + (2 * -18) = -802
        -- PE2 = 6202 + (2 * -50) = 6102
        -- PE3 = 2680 + (2 * 74) = 2828
        --------------------------------------------------------
        assert acc_array_o(0) = to_signed(-408, ACC_WIDTH)

            report "FAIL: PE0 second MAC incorrect"

            severity failure;


        assert acc_array_o(1) = to_signed(-802, ACC_WIDTH)

            report "FAIL: PE1 second MAC incorrect"

            severity failure;


        assert acc_array_o(2) = to_signed(6102, ACC_WIDTH)

            report "FAIL: PE2 second MAC incorrect"

            severity failure;


        assert acc_array_o(3) = to_signed(2828, ACC_WIDTH)

            report "FAIL: PE3 second MAC incorrect"

            severity failure;


        report "PASS: Second packed word processed correctly";


        --------------------------------------------------------
        -- TEST 5: PARALLEL MAC DISABLED
        --------------------------------------------------------
        report "TEST 5: MAC disabled";

        wait until falling_edge(clk);

        mac_en_i <= '0';

        pixel_i <= to_unsigned(255, PIXEL_WIDTH);

        packed_weight_i <= x"FFFFFFFF";


        wait until rising_edge(clk);

        wait for 1 ns;


        assert acc_array_o(0) = to_signed(-408, ACC_WIDTH)

            report "FAIL: PE0 accumulator changed"

            severity failure;


        assert acc_array_o(1) = to_signed(-802, ACC_WIDTH)

            report "FAIL: PE1 accumulator changed"

            severity failure;


        assert acc_array_o(2) = to_signed(6102, ACC_WIDTH)

            report "FAIL: PE2 accumulator changed"

            severity failure;


        assert acc_array_o(3) = to_signed(2828, ACC_WIDTH)

            report "FAIL: PE3 accumulator changed"

            severity failure;


        report "PASS: All four accumulators held their values";


        --------------------------------------------------------
        -- TEST 6: CLEAR ALL FOUR ACCUMULATORS
        --------------------------------------------------------
        report "TEST 6: Clear all accumulators";

        wait until falling_edge(clk);

        clr_acc_i <= '1';


        wait until rising_edge(clk);

        wait for 1 ns;


        for i in 0 to CONV_FILTERS - 1 loop

            assert acc_array_o(i) = to_signed(0, ACC_WIDTH)

                report "FAIL: Accumulator clear incorrect"

                severity failure;

        end loop;


        report "PASS: All four accumulators cleared";


        --------------------------------------------------------
        -- FINISH VERIFICATION
        --------------------------------------------------------
        wait until falling_edge(clk);

        clr_acc_i <= '0';

        report "====================================";

        report "SUCCESS: CONV_PE_ARRAY VERIFICATION PASSED!";

        report "====================================";

        wait;


    end process;


end architecture sim;
