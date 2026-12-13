
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_pool_ram is
end entity tb_pool_ram;


architecture sim of tb_pool_ram is

    ----------------------------------------------------------------
    -- CLOCK
    ----------------------------------------------------------------
    signal clk : std_logic := '0';


    ----------------------------------------------------------------
    -- TEST PHASE
    ----------------------------------------------------------------
    signal test_phase : integer := 0;


    ----------------------------------------------------------------
    -- RAM CONTROL
    ----------------------------------------------------------------
    signal pool_we : std_logic := '0';
    signal pool_re : std_logic := '0';


    ----------------------------------------------------------------
    -- GLOBAL ADDRESS
    ----------------------------------------------------------------
    signal pool_addr : pool_addr_t :=
        (others => '0');


    ----------------------------------------------------------------
    -- DATA INTERFACE
    ----------------------------------------------------------------
    signal pool_wr_data : pool_t :=
        (others => '0');

    signal pool_rd_data : pool_t;

    signal pool_rd_valid : std_logic;


    ----------------------------------------------------------------
    -- TEST ADDRESS ARRAY
    ----------------------------------------------------------------
    type address_array_t is array (
        0 to 6
    ) of integer;


    constant TEST_ADDR : address_array_t := (

        0 => 0,
        1 => 168,
        2 => 169,
        3 => 241,
        4 => 338,
        5 => 507,
        6 => 675

    );


    ----------------------------------------------------------------
    -- EXPECTED DATA ARRAY
    ----------------------------------------------------------------
    type data_array_t is array (
        0 to 6
    ) of pool_t;


    constant EXPECTED_DATA : data_array_t := (

        0 => to_unsigned(0, POOL_DATA_WIDTH),

        1 => to_unsigned(255, POOL_DATA_WIDTH),

        2 => to_unsigned(128, POOL_DATA_WIDTH),

        3 => to_unsigned(17, POOL_DATA_WIDTH),

        4 => to_unsigned(200, POOL_DATA_WIDTH),

        5 => to_unsigned(1, POOL_DATA_WIDTH),

        6 => to_unsigned(254, POOL_DATA_WIDTH)

    );


begin

    ----------------------------------------------------------------
    -- CLOCK GENERATION: 50 MHz
    ----------------------------------------------------------------
    clk <= not clk after 10 ns;


    ----------------------------------------------------------------
    -- DEVICE UNDER TEST
    ----------------------------------------------------------------
    DUT: entity work.pool_ram

        port map (

            clk           => clk,

            pool_we       => pool_we,
            pool_re       => pool_re,

            pool_addr     => pool_addr,

            pool_wr_data  => pool_wr_data,

            pool_rd_data  => pool_rd_data,
            pool_rd_valid => pool_rd_valid

        );


    ----------------------------------------------------------------
    -- TEST PROCESS
    ----------------------------------------------------------------
    stim_proc: process

        procedure clock_tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;


        procedure set_address (
            constant addr_value : in integer
        ) is
        begin
            pool_addr <= to_unsigned(
                addr_value,
                POOL_ADDR_WIDTH
            );
        end procedure;


    begin

        ------------------------------------------------------------
        -- TEST 1 TO 7: WRITE DATA TO ALL CHANNEL REGIONS
        ------------------------------------------------------------
        for i in 0 to 6 loop

            test_phase <= i + 1;

            pool_we <= '1';
            pool_re <= '0';

            set_address(TEST_ADDR(i));

            pool_wr_data <= EXPECTED_DATA(i);

            clock_tick;


            report "PASS: Write global address "
                & integer'image(TEST_ADDR(i))
                & ", unsigned data = "
                & integer'image(to_integer(EXPECTED_DATA(i)))

                severity note;

        end loop;


        ------------------------------------------------------------
        -- TEST 8 TO 14: READ BACK ALL STORED DATA
        ------------------------------------------------------------
        pool_we <= '0';

        for i in 0 to 6 loop

            test_phase <= i + 8;

            pool_re <= '1';

            set_address(TEST_ADDR(i));

            clock_tick;


            --------------------------------------------------------
            -- CHECK READ VALID
            --------------------------------------------------------
            assert pool_rd_valid = '1'

                report "FAIL: Read valid at global address "
                    & integer'image(TEST_ADDR(i))

                severity failure;


            --------------------------------------------------------
            -- CHECK UNSIGNED DATA
            --------------------------------------------------------
            assert pool_rd_data = EXPECTED_DATA(i)

                report "FAIL: Read data mismatch at global address "
                    & integer'image(TEST_ADDR(i))

                severity failure;


            report "PASS: Read global address "
                & integer'image(TEST_ADDR(i))
                & ", unsigned data = "
                & integer'image(to_integer(pool_rd_data))

                severity note;

        end loop;


        ------------------------------------------------------------
        -- TEST 15: READ ENABLE DISABLED
        ------------------------------------------------------------
        test_phase <= 15;

        pool_re <= '0';

        clock_tick;


        assert pool_rd_valid = '0'

            report "FAIL: Read valid should be zero"

            severity failure;


        assert pool_rd_data = EXPECTED_DATA(6)

            report "FAIL: Output should hold previous data"

            severity failure;


        report "PASS: POOL read disabled"

            severity note;


        ------------------------------------------------------------
        -- TEST 16: INVALID READ ADDRESS 676
        ------------------------------------------------------------
        test_phase <= 16;

        pool_re <= '1';

        set_address(676);

        clock_tick;


        assert pool_rd_valid = '0'

            report "FAIL: Invalid address 676 should not be valid"

            severity failure;


        assert pool_rd_data = to_unsigned(0, POOL_DATA_WIDTH)

            report "FAIL: Invalid read should return zero"

            severity failure;


        report "PASS: Invalid read address 676 rejected"

            severity note;


        ------------------------------------------------------------
        -- TEST 17: INVALID READ ADDRESS 1023
        ------------------------------------------------------------
        test_phase <= 17;

        set_address(1023);

        clock_tick;


        assert pool_rd_valid = '0'

            report "FAIL: Invalid address 1023 should not be valid"

            severity failure;


        assert pool_rd_data = to_unsigned(0, POOL_DATA_WIDTH)

            report "FAIL: Invalid address 1023 should return zero"

            severity failure;


        report "PASS: Invalid read address 1023 rejected"

            severity note;


        ------------------------------------------------------------
        -- TEST 18: INVALID WRITE ADDRESS 676
        ------------------------------------------------------------
        test_phase <= 18;

        pool_re <= '0';
        pool_we <= '1';

        set_address(676);

        pool_wr_data <= to_unsigned(
            165,
            POOL_DATA_WIDTH
        );

        clock_tick;


        report "PASS: Invalid write address 676 ignored"

            severity note;


        ------------------------------------------------------------
        -- TEST 19: VERIFY LAST VALID ADDRESS
        ------------------------------------------------------------
        test_phase <= 19;

        pool_we <= '0';
        pool_re <= '1';

        set_address(675);

        clock_tick;


        assert pool_rd_valid = '1'

            report "FAIL: Last valid address should remain readable"

            severity failure;


        assert pool_rd_data = EXPECTED_DATA(6)

            report "FAIL: Invalid write corrupted valid data"

            severity failure;


        report "PASS: Valid data preserved after invalid write"

            severity note;


        ------------------------------------------------------------
        -- TEST 20: SIMULTANEOUS READ AND WRITE
        ------------------------------------------------------------
        test_phase <= 20;

        pool_we <= '1';
        pool_re <= '1';

        set_address(169);

        pool_wr_data <= to_unsigned(
            77,
            POOL_DATA_WIDTH
        );

        clock_tick;


        assert pool_rd_valid = '0'

            report "FAIL: Write priority should disable read valid"

            severity failure;


        report "PASS: Write priority when both enables are active"

            severity note;


        ------------------------------------------------------------
        -- TEST 21: VERIFY SIMULTANEOUS WRITE
        ------------------------------------------------------------
        test_phase <= 21;

        pool_we <= '0';
        pool_re <= '1';

        set_address(169);

        clock_tick;


        assert pool_rd_valid = '1'

            report "FAIL: Read valid after simultaneous write"

            severity failure;


        assert pool_rd_data = to_unsigned(
            77,
            POOL_DATA_WIDTH
        )

            report "FAIL: Simultaneous write data mismatch"

            severity failure;


        report "PASS: Simultaneous write data verified"

            severity note;


        ------------------------------------------------------------
        -- TEST COMPLETED
        ------------------------------------------------------------
        test_phase <= 22;

        pool_re <= '0';


        report "SUCCESS: POOL_RAM verification passed!"

            severity note;


        wait;

    end process;

end architecture sim;
