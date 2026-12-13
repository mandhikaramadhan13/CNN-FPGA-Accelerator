
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_maxpool_requant_poolram is
end entity tb_maxpool_requant_poolram;


architecture sim of tb_maxpool_requant_poolram is


    ------------------------------------------------------------
    -- CLOCK AND RESET
    ------------------------------------------------------------
    signal clk : std_logic := '0';

    signal rst_n : std_logic := '0';


    ------------------------------------------------------------
    -- MAXPOOL INTERFACE
    ------------------------------------------------------------
    signal pool_en_i : std_logic := '0';

    signal pool_first_i : std_logic := '0';

    signal pool_data_i : fmap_t := (others => '0');

    signal pool_max_o : fmap_t;


    ------------------------------------------------------------
    -- REQUANTIZER INTERFACE
    ------------------------------------------------------------
    signal requant_en_i : std_logic := '0';

    signal requant_data_o : pixel_t;


    ------------------------------------------------------------
    -- POOL RAM INTERFACE
    ------------------------------------------------------------
    signal pool_we : std_logic := '0';

    signal pool_re : std_logic := '0';

    signal pool_addr : pool_addr_t := (others => '0');

    signal pool_wr_data : pool_t := (others => '0');

    signal pool_rd_data : pool_t;

    signal pool_rd_valid : std_logic;


    ------------------------------------------------------------
    -- TEST WINDOW TYPES
    ------------------------------------------------------------
    type pool_window_t is array (
        0 to 3
    ) of fmap_t;


    type pool_windows_t is array (
        0 to 3
    ) of pool_window_t;


    ------------------------------------------------------------
    -- FOUR TEST WINDOWS
    ------------------------------------------------------------
    constant TEST_WINDOWS : pool_windows_t := (

        0 => (
            to_signed(10000, ACC_WIDTH),
            to_signed(5000, ACC_WIDTH),
            to_signed(8000, ACC_WIDTH),
            to_signed(9000, ACC_WIDTH)
        ),

        1 => (
            to_signed(168, ACC_WIDTH),
            to_signed(200, ACC_WIDTH),
            to_signed(100, ACC_WIDTH),
            to_signed(150, ACC_WIDTH)
        ),

        2 => (
            to_signed(85000, ACC_WIDTH),
            to_signed(90000, ACC_WIDTH),
            to_signed(80000, ACC_WIDTH),
            to_signed(1000, ACC_WIDTH)
        ),

        3 => (
            to_signed(500, ACC_WIDTH),
            to_signed(400, ACC_WIDTH),
            to_signed(300, ACC_WIDTH),
            to_signed(200, ACC_WIDTH)
        )

    );


    ------------------------------------------------------------
    -- EXPECTED MAXIMUM
    ------------------------------------------------------------
    type max_array_t is array (
        0 to 3
    ) of fmap_t;


    constant EXPECTED_MAX : max_array_t := (

        0 => to_signed(10000, ACC_WIDTH),

        1 => to_signed(200, ACC_WIDTH),

        2 => to_signed(90000, ACC_WIDTH),

        3 => to_signed(500, ACC_WIDTH)

    );


    ------------------------------------------------------------
    -- POOL RAM ADDRESS
    ------------------------------------------------------------
    type addr_array_t is array (
        0 to 3
    ) of natural;


    constant TEST_ADDR : addr_array_t := (

        0 => 0,

        1 => 1,

        2 => 169,

        3 => 675

    );


    ------------------------------------------------------------
    -- EXPECTED UINT8 DATA
    ------------------------------------------------------------
    type byte_array_t is array (
        0 to 3
    ) of pool_t;


    constant EXPECTED_DATA : byte_array_t := (

        0 => x"1E",

        1 => x"01",

        2 => x"FF",

        3 => x"01"

    );


begin


    ------------------------------------------------------------
    -- 50 MHz CLOCK
    ------------------------------------------------------------
    clk <= not clk after 10 ns;


    ------------------------------------------------------------
    -- MODULE 1: MAXPOOL
    ------------------------------------------------------------
    U_MAXPOOL: entity work.maxpool_2x2

        port map (

            clk => clk,

            rst_n => rst_n,

            pool_en_i => pool_en_i,

            pool_first_i => pool_first_i,

            pool_data_i => pool_data_i,

            pool_max_o => pool_max_o

        );


    ------------------------------------------------------------
    -- MODULE 2: REQUANTIZER
    ------------------------------------------------------------
    U_REQUANTIZER: entity work.requantizer

        port map (

            requant_en_i => requant_en_i,

            pool_max_i => pool_max_o,

            requant_data_o => requant_data_o

        );


    ------------------------------------------------------------
    -- MODULE 3: POOL RAM
    ------------------------------------------------------------
    U_POOL_RAM: entity work.pool_ram

        port map (

            clk => clk,

            pool_we => pool_we,

            pool_re => pool_re,

            pool_addr => pool_addr,

            pool_wr_data => pool_wr_data,

            pool_rd_data => pool_rd_data,

            pool_rd_valid => pool_rd_valid

        );


    ------------------------------------------------------------
    -- MAIN TEST PROCESS
    ------------------------------------------------------------
    stimulus: process

    begin


        --------------------------------------------------------
        -- TEST 1: INITIAL RESET
        --------------------------------------------------------
        report "========================================";

        report "TEST 1: Initial reset";


        rst_n <= '0';

        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_max_o = to_signed(0, ACC_WIDTH)

            report "FAIL: MaxPool reset incorrect"

            severity failure;


        report "PASS: MaxPool reset";


        --------------------------------------------------------
        -- TEST 2:
        -- MAXPOOL + REQUANTIZATION + POOL RAM WRITE
        --------------------------------------------------------
        report "TEST 2: Process and write four pooling windows";


        rst_n <= '1';


        for w in 0 to 3 loop


            ----------------------------------------------------
            -- FETCH FOUR ELEMENTS OF ONE POOLING WINDOW
            ----------------------------------------------------
            for k in 0 to 3 loop


                wait until falling_edge(clk);


                pool_en_i <= '1';

                pool_data_i <= TEST_WINDOWS(w)(k);


                if k = 0 then

                    pool_first_i <= '1';

                else

                    pool_first_i <= '0';

                end if;


                wait until rising_edge(clk);

                wait for 1 ns;


            end loop;


            ----------------------------------------------------
            -- FINISH MAXPOOL WINDOW
            ----------------------------------------------------
            pool_en_i <= '0';

            pool_first_i <= '0';


            ----------------------------------------------------
            -- CHECK MAXPOOL RESULT
            ----------------------------------------------------
            assert pool_max_o = EXPECTED_MAX(w)

                report "FAIL: MaxPool result at window "
                    & integer'image(w)

                severity failure;


            ----------------------------------------------------
            -- ENABLE REQUANTIZATION
            ----------------------------------------------------
            requant_en_i <= '1';

            wait for 1 ns;


            ----------------------------------------------------
            -- CHECK REQUANTIZER RESULT
            ----------------------------------------------------
            assert requant_data_o = EXPECTED_DATA(w)

                report "FAIL: Requantization result at window "
                    & integer'image(w)

                severity failure;


            report "PASS: MaxPool + Requantizer window "
                & integer'image(w);


            ----------------------------------------------------
            -- WRITE UINT8 RESULT TO POOL RAM
            ----------------------------------------------------
            wait until falling_edge(clk);


            pool_addr <= to_unsigned(

                TEST_ADDR(w),

                POOL_ADDR_WIDTH

            );


            pool_wr_data <= unsigned(requant_data_o);

            pool_we <= '1';

            pool_re <= '0';


            wait until rising_edge(clk);

            wait for 1 ns;


            pool_we <= '0';

            requant_en_i <= '0';


            report "PASS: POOL_RAM write address "
                & integer'image(TEST_ADDR(w));


        end loop;


        --------------------------------------------------------
        -- TEST 3: READ BACK FOUR POOL RAM LOCATIONS
        --------------------------------------------------------
        report "TEST 3: Read back POOL_RAM";


        for w in 0 to 3 loop


            wait until falling_edge(clk);


            pool_addr <= to_unsigned(

                TEST_ADDR(w),

                POOL_ADDR_WIDTH

            );


            pool_we <= '0';

            pool_re <= '1';


            wait until rising_edge(clk);

            wait for 1 ns;


            ----------------------------------------------------
            -- CHECK READ VALID
            ----------------------------------------------------
            assert pool_rd_valid = '1'

                report "FAIL: POOL_RAM read valid at address "
                    & integer'image(TEST_ADDR(w))

                severity failure;


            ----------------------------------------------------
            -- CHECK READ DATA
            ----------------------------------------------------
            assert pool_rd_data = EXPECTED_DATA(w)

                report "FAIL: POOL_RAM readback at address "
                    & integer'image(TEST_ADDR(w))

                severity failure;


            report "PASS: POOL_RAM readback address "
                & integer'image(TEST_ADDR(w));


            pool_re <= '0';


        end loop;


        --------------------------------------------------------
        -- TEST 4: INVALID READ ADDRESS
        --------------------------------------------------------
        report "TEST 4: Invalid read address";


        wait until falling_edge(clk);


        pool_addr <= to_unsigned(

            POOL_DEPTH,

            POOL_ADDR_WIDTH

        );


        pool_we <= '0';

        pool_re <= '1';


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_rd_valid = '0'

            report "FAIL: Invalid read accepted"

            severity failure;


        assert pool_rd_data = to_unsigned(0, POOL_WIDTH)

            report "FAIL: Invalid read output not zero"

            severity failure;


        report "PASS: Invalid read rejected";


        --------------------------------------------------------
        -- TEST 5: INVALID WRITE ADDRESS
        --------------------------------------------------------
        report "TEST 5: Invalid write address";


        wait until falling_edge(clk);


        pool_re <= '0';

        pool_we <= '1';

        pool_addr <= to_unsigned(

            POOL_DEPTH,

            POOL_ADDR_WIDTH

        );

        pool_wr_data <= x"AA";


        wait until rising_edge(clk);

        wait for 1 ns;


        pool_we <= '0';


        report "PASS: Invalid write request ignored";


        --------------------------------------------------------
        -- TEST 6: VERIFY LAST VALID LOCATION
        --------------------------------------------------------
        report "TEST 6: Verify last valid address";


        wait until falling_edge(clk);


        pool_addr <= to_unsigned(

            POOL_DEPTH - 1,

            POOL_ADDR_WIDTH

        );

        pool_we <= '0';

        pool_re <= '1';


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_rd_valid = '1'

            report "FAIL: Last valid address not readable"

            severity failure;


        assert pool_rd_data = x"01"

            report "FAIL: Last valid data corrupted"

            severity failure;


        report "PASS: Address 675 remains correct";


        --------------------------------------------------------
        -- ALL TESTS COMPLETED
        --------------------------------------------------------
        pool_re <= '0';


        report "========================================";

        report "SUCCESS: MAXPOOL_REQUANT_POOLRAM VERIFICATION PASSED!";

        report "========================================";


        wait;


    end process;


end architecture sim;
