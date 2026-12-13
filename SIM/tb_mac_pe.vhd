
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_mac_pe is
end entity tb_mac_pe;


architecture sim of tb_mac_pe is

    ------------------------------------------------------------
    -- TESTBENCH SIGNALS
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
    -- MAC DATA INPUT
    ------------------------------------------------------------
    signal pixel_i : pixel_t := (others => '0');

    signal weight_i : weight_t := (others => '0');

    signal bias_i : bias_t := (others => '0');


    ------------------------------------------------------------
    -- MAC OUTPUT
    ------------------------------------------------------------
    signal acc_o : acc_t;


begin

    ------------------------------------------------------------
    -- CLOCK GENERATOR
    -- 50 MHz = 20 ns period
    ------------------------------------------------------------
    clk <= not clk after 10 ns;


    ------------------------------------------------------------
    -- DUT: MAC PROCESSING ELEMENT
    ------------------------------------------------------------
    DUT: entity work.mac_pe

        port map (

            clk => clk,

            rst_n => rst_n,

            clr_acc_i => clr_acc_i,

            load_bias_i => load_bias_i,

            mac_en_i => mac_en_i,

            pixel_i => pixel_i,

            weight_i => weight_i,

            bias_i => bias_i,

            acc_o => acc_o

        );


    ------------------------------------------------------------
    -- TEST PROCEDURE
    ------------------------------------------------------------
    stimulus: process

    begin

        --------------------------------------------------------
        -- TEST 1: INITIAL RESET
        --------------------------------------------------------
        report "TEST 1: Initial reset";

        rst_n <= '0';

        wait until rising_edge(clk);
        wait until rising_edge(clk);

        wait for 1 ns;

        assert acc_o = to_signed(0, ACC_WIDTH)

            report "FAIL: Accumulator reset incorrect"

            severity failure;

        report "PASS: Accumulator reset";


        rst_n <= '1';


        --------------------------------------------------------
        -- TEST 2: CLEAR ACCUMULATOR
        --------------------------------------------------------
        report "TEST 2: Clear accumulator";

        wait until falling_edge(clk);

        clr_acc_i <= '1';

        wait until rising_edge(clk);

        wait for 1 ns;

        assert acc_o = to_signed(0, ACC_WIDTH)

            report "FAIL: Clear accumulator incorrect"

            severity failure;

        report "PASS: Clear accumulator";


        --------------------------------------------------------
        -- TEST 3: LOAD BIAS
        --------------------------------------------------------
        report "TEST 3: Load bias";

        wait until falling_edge(clk);

        clr_acc_i <= '0';

        load_bias_i <= '1';

        bias_i <= to_signed(-936, ACC_WIDTH);

        wait until rising_edge(clk);

        wait for 1 ns;

        assert acc_o = to_signed(-936, ACC_WIDTH)

            report "FAIL: Bias loading incorrect"

            severity failure;

        report "PASS: Bias loaded = -936";


        --------------------------------------------------------
        -- TEST 4: MAC WITH NEGATIVE WEIGHT
        --
        -- ACC = -936 + (10 x -3)
        -- ACC = -966
        --------------------------------------------------------
        report "TEST 4: Negative weight multiplication";

        wait until falling_edge(clk);

        load_bias_i <= '0';

        mac_en_i <= '1';

        pixel_i <= to_unsigned(10, PIXEL_WIDTH);

        weight_i <= to_signed(-3, WEIGHT_WIDTH);

        wait until rising_edge(clk);

        wait for 1 ns;

        assert acc_o = to_signed(-966, ACC_WIDTH)

            report "FAIL: Negative multiplication incorrect"

            severity failure;

        report "PASS: ACC = -966";


        --------------------------------------------------------
        -- TEST 5: ACCUMULATE SECOND PRODUCT
        --
        -- ACC = -966 + (20 x 4)
        -- ACC = -886
        --------------------------------------------------------
        report "TEST 5: Second MAC operation";

        wait until falling_edge(clk);

        pixel_i <= to_unsigned(20, PIXEL_WIDTH);

        weight_i <= to_signed(4, WEIGHT_WIDTH);

        wait until rising_edge(clk);

        wait for 1 ns;

        assert acc_o = to_signed(-886, ACC_WIDTH)

            report "FAIL: MAC accumulation incorrect"

            severity failure;

        report "PASS: ACC = -886";


        --------------------------------------------------------
        -- TEST 6: ACCUMULATOR HOLDS WHEN MAC DISABLED
        --------------------------------------------------------
        report "TEST 6: MAC disabled";

        wait until falling_edge(clk);

        mac_en_i <= '0';

        wait until rising_edge(clk);

        wait for 1 ns;

        assert acc_o = to_signed(-886, ACC_WIDTH)

            report "FAIL: Accumulator changed while disabled"

            severity failure;

        report "PASS: Accumulator held = -886";


        --------------------------------------------------------
        -- TEST 7: UNSIGNED PIXEL 255
        -- SIGNED WEIGHT -128
        --
        -- 255 x -128 = -32640
        --------------------------------------------------------
        report "TEST 7: Maximum unsigned pixel";

        wait until falling_edge(clk);

        clr_acc_i <= '1';

        wait until rising_edge(clk);

        wait for 1 ns;

        assert acc_o = to_signed(0, ACC_WIDTH)

            report "FAIL: Clear before unsigned pixel test"

            severity failure;


        wait until falling_edge(clk);

        clr_acc_i <= '0';

        mac_en_i <= '1';

        pixel_i <= to_unsigned(255, PIXEL_WIDTH);

        weight_i <= to_signed(-128, WEIGHT_WIDTH);

        wait until rising_edge(clk);

        wait for 1 ns;

        assert acc_o = to_signed(-32640, ACC_WIDTH)

            report "FAIL: Unsigned pixel handling incorrect"

            severity failure;

        report "PASS: 255 x (-128) = -32640";


        --------------------------------------------------------
        -- TEST 8: MAXIMUM POSITIVE WEIGHT
        --
        -- 255 x 127 = 32385
        --------------------------------------------------------
        report "TEST 8: Maximum positive weight";

        wait until falling_edge(clk);

        clr_acc_i <= '1';

        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        clr_acc_i <= '0';

        pixel_i <= to_unsigned(255, PIXEL_WIDTH);

        weight_i <= to_signed(127, WEIGHT_WIDTH);

        wait until rising_edge(clk);

        wait for 1 ns;

        assert acc_o = to_signed(32385, ACC_WIDTH)

            report "FAIL: Maximum positive multiplication incorrect"

            severity failure;

        report "PASS: 255 x 127 = 32385";


        --------------------------------------------------------
        -- ALL TESTS COMPLETED
        --------------------------------------------------------
        mac_en_i <= '0';

        report "====================================";

        report "SUCCESS: MAC_PE VERIFICATION PASSED!";

        report "====================================";

        wait;

    end process;

end architecture sim;
