
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_maxpool_2x2 is
end entity tb_maxpool_2x2;


architecture sim of tb_maxpool_2x2 is


    ------------------------------------------------------------
    -- CLOCK AND RESET
    ------------------------------------------------------------
    signal clk : std_logic := '0';

    signal rst_n : std_logic := '0';


    ------------------------------------------------------------
    -- POOL CONTROL
    ------------------------------------------------------------
    signal pool_en_i : std_logic := '0';

    signal pool_first_i : std_logic := '0';


    ------------------------------------------------------------
    -- POOL DATA
    ------------------------------------------------------------
    signal pool_data_i : fmap_t := (others => '0');


    ------------------------------------------------------------
    -- MAXIMUM OUTPUT
    ------------------------------------------------------------
    signal pool_max_o : fmap_t;


begin


    ------------------------------------------------------------
    -- CLOCK GENERATOR
    -- 50 MHz = 20 ns
    ------------------------------------------------------------
    clk <= not clk after 10 ns;


    ------------------------------------------------------------
    -- DUT
    ------------------------------------------------------------
    DUT: entity work.maxpool_2x2

        port map (

            clk => clk,

            rst_n => rst_n,

            pool_en_i => pool_en_i,

            pool_first_i => pool_first_i,

            pool_data_i => pool_data_i,

            pool_max_o => pool_max_o

        );


    ------------------------------------------------------------
    -- MAIN TEST PROCESS
    ------------------------------------------------------------
    stimulus: process

    begin


        --------------------------------------------------------
        -- TEST 1: INITIAL RESET
        --------------------------------------------------------
        report "TEST 1: Initial reset";

        rst_n <= '0';

        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_max_o = to_signed(0, FMAP_WIDTH)

            report "FAIL: Pool maximum reset incorrect"

            severity failure;


        report "PASS: Pool maximum reset";


        --------------------------------------------------------
        -- TEST 2: MAXIMUM ON FOURTH ELEMENT
        --
        -- Inputs: 12, 25, 8, 40
        -- Expected: 40
        --------------------------------------------------------
        report "TEST 2: Maximum on fourth element";


        wait until falling_edge(clk);

        rst_n <= '1';

        pool_en_i <= '1';

        pool_first_i <= '1';

        pool_data_i <= to_signed(12, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;

        assert pool_max_o = to_signed(12, FMAP_WIDTH)

            report "FAIL: First element initialization"

            severity failure;


        wait until falling_edge(clk);

        pool_first_i <= '0';

        pool_data_i <= to_signed(25, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;

        assert pool_max_o = to_signed(25, FMAP_WIDTH)

            report "FAIL: Second element comparison"

            severity failure;


        wait until falling_edge(clk);

        pool_data_i <= to_signed(8, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;

        assert pool_max_o = to_signed(25, FMAP_WIDTH)

            report "FAIL: Third element comparison"

            severity failure;


        wait until falling_edge(clk);

        pool_data_i <= to_signed(40, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;

        assert pool_max_o = to_signed(40, FMAP_WIDTH)

            report "FAIL: Fourth element comparison"

            severity failure;


        report "PASS: Maximum of {12,25,8,40} = 40";


        --------------------------------------------------------
        -- TEST 3: MAXIMUM ON FIRST ELEMENT
        --
        -- Inputs: 100, 20, 30, 40
        -- Expected: 100
        --------------------------------------------------------
        report "TEST 3: Maximum on first element";


        wait until falling_edge(clk);

        pool_first_i <= '1';

        pool_data_i <= to_signed(100, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_first_i <= '0';

        pool_data_i <= to_signed(20, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_data_i <= to_signed(30, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_data_i <= to_signed(40, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_max_o = to_signed(100, FMAP_WIDTH)

            report "FAIL: Maximum on first element"

            severity failure;


        report "PASS: Maximum of {100,20,30,40} = 100";


        --------------------------------------------------------
        -- TEST 4: ALL NEGATIVE INPUTS
        --
        -- Inputs: -10, -7, -25, -9
        -- Expected: -7
        --------------------------------------------------------
        report "TEST 4: All negative inputs";


        wait until falling_edge(clk);

        pool_first_i <= '1';

        pool_data_i <= to_signed(-10, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_first_i <= '0';

        pool_data_i <= to_signed(-7, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_data_i <= to_signed(-25, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_data_i <= to_signed(-9, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_max_o = to_signed(-7, FMAP_WIDTH)

            report "FAIL: Negative pooling incorrect"

            severity failure;


        report "PASS: Maximum of {-10,-7,-25,-9} = -7";


        --------------------------------------------------------
        -- TEST 5: TIED MAXIMUM VALUES
        --
        -- Inputs: 5, 5, -2, 5
        -- Expected: 5
        --------------------------------------------------------
        report "TEST 5: Tied maximum values";


        wait until falling_edge(clk);

        pool_first_i <= '1';

        pool_data_i <= to_signed(5, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_first_i <= '0';

        pool_data_i <= to_signed(5, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_data_i <= to_signed(-2, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_data_i <= to_signed(5, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_max_o = to_signed(5, FMAP_WIDTH)

            report "FAIL: Tied maximum incorrect"

            severity failure;


        report "PASS: Tied maximum = 5";


        --------------------------------------------------------
        -- TEST 6: MAC/POOL DISABLED
        -- OUTPUT MUST HOLD ITS PREVIOUS VALUE
        --------------------------------------------------------
        report "TEST 6: Pooling disabled";


        wait until falling_edge(clk);

        pool_en_i <= '0';

        pool_first_i <= '0';

        pool_data_i <= to_signed(999, FMAP_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_max_o = to_signed(5, FMAP_WIDTH)

            report "FAIL: Pool maximum changed while disabled"

            severity failure;


        report "PASS: Pool maximum held while disabled";


        --------------------------------------------------------
        -- TEST 7: SIGNED EXTREME VALUES
        --
        -- INT32_MIN, INT32_MAX, -1, 0
        -- Expected: INT32_MAX
        --------------------------------------------------------
        report "TEST 7: Extreme signed values";


        wait until falling_edge(clk);

        pool_en_i <= '1';

        pool_first_i <= '1';

        pool_data_i <= to_signed(-2147483647 - 1, ACC_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_first_i <= '0';

        pool_data_i <= to_signed(2147483647, ACC_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_data_i <= to_signed(-1, ACC_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        wait until falling_edge(clk);

        pool_data_i <= to_signed(0, ACC_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_max_o = to_signed(2147483647, ACC_WIDTH)

            report "FAIL: Extreme signed comparison"

            severity failure;


        report "PASS: Extreme signed comparison";


        --------------------------------------------------------
        -- ALL TESTS COMPLETED
        --------------------------------------------------------
        pool_en_i <= '0';

        report "====================================";

        report "SUCCESS: MAXPOOL_2X2 VERIFICATION PASSED!";

        report "====================================";


        wait;


    end process;


end architecture sim;
