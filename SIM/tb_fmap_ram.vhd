
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_fmap_ram is
end entity tb_fmap_ram;


architecture sim of tb_fmap_ram is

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
    signal fmap_we : std_logic := '0';
    signal fmap_re : std_logic := '0';


    ----------------------------------------------------------------
    -- GLOBAL ADDRESS
    ----------------------------------------------------------------
    signal fmap_addr : fmap_addr_t :=
        (others => '0');


    ----------------------------------------------------------------
    -- DATA INTERFACE
    ----------------------------------------------------------------
    signal fmap_wr_data : fmap_t :=
        (others => '0');

    signal fmap_rd_data : fmap_t;

    signal fmap_rd_valid : std_logic;


    ----------------------------------------------------------------
    -- TEST ADDRESS ARRAY
    ----------------------------------------------------------------
    type address_array_t is array (
        0 to 5
    ) of integer;

    constant TEST_ADDR : address_array_t := (

        0 => 0,
        1 => 675,
        2 => 676,
        3 => 1352,
        4 => 2028,
        5 => 2703

    );


    ----------------------------------------------------------------
    -- EXPECTED DATA ARRAY
    ----------------------------------------------------------------
    type data_array_t is array (
        0 to 5
    ) of fmap_t;

    constant EXPECTED_DATA : data_array_t := (

        0 => to_signed(42, ACC_WIDTH),

        1 => to_signed(2147483647, ACC_WIDTH),

        2 => to_signed(-7, ACC_WIDTH),

        3 => to_signed(4660, ACC_WIDTH),

        4 => to_signed(-32768, ACC_WIDTH),

        5 => to_signed(-2147483647 - 1, ACC_WIDTH)

    );


begin

    ----------------------------------------------------------------
    -- CLOCK GENERATION: 50 MHz
    ----------------------------------------------------------------
    clk <= not clk after 10 ns;


    ----------------------------------------------------------------
    -- DEVICE UNDER TEST
    ----------------------------------------------------------------
    DUT: entity work.fmap_ram

        port map (

            clk           => clk,

            fmap_we       => fmap_we,
            fmap_re       => fmap_re,

            fmap_addr     => fmap_addr,

            fmap_wr_data  => fmap_wr_data,

            fmap_rd_data  => fmap_rd_data,
            fmap_rd_valid => fmap_rd_valid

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
            fmap_addr <= to_unsigned(
                addr_value,
                FMAP_ADDR_WIDTH
            );
        end procedure;


    begin

        ------------------------------------------------------------
        -- TEST 1 TO 6: WRITE DATA TO ALL FOUR FILTER REGIONS
        ------------------------------------------------------------
        for i in 0 to 5 loop

            test_phase <= i + 1;

            fmap_we <= '1';
            fmap_re <= '0';

            set_address(TEST_ADDR(i));

            fmap_wr_data <= EXPECTED_DATA(i);

            clock_tick;


            report "PASS: Write global address "
                & integer'image(TEST_ADDR(i))

                severity note;

        end loop;


        ------------------------------------------------------------
        -- TEST 7 TO 12: READ BACK ALL STORED DATA
        ------------------------------------------------------------
        fmap_we <= '0';

        for i in 0 to 5 loop

            test_phase <= i + 7;

            fmap_re <= '1';

            set_address(TEST_ADDR(i));

            clock_tick;


            --------------------------------------------------------
            -- CHECK READ VALID
            --------------------------------------------------------
            assert fmap_rd_valid = '1'

                report "FAIL: Read valid at global address "
                    & integer'image(TEST_ADDR(i))

                severity failure;


            --------------------------------------------------------
            -- CHECK SIGNED DATA
            --------------------------------------------------------
            assert fmap_rd_data = EXPECTED_DATA(i)

                report "FAIL: Read data mismatch at global address "
                    & integer'image(TEST_ADDR(i))

                severity failure;


            report "PASS: Read global address "
                & integer'image(TEST_ADDR(i))
                & ", signed data = "
                & integer'image(to_integer(fmap_rd_data))

                severity note;

        end loop;


        ------------------------------------------------------------
        -- TEST 13: READ ENABLE DISABLED
        ------------------------------------------------------------
        test_phase <= 13;

        fmap_re <= '0';

        clock_tick;


        assert fmap_rd_valid = '0'

            report "FAIL: Read valid should be zero"

            severity failure;


        -- Last valid data should be held
        assert fmap_rd_data = EXPECTED_DATA(5)

            report "FAIL: Output should hold previous data"

            severity failure;


        report "PASS: FMAP read disabled"

            severity note;


        ------------------------------------------------------------
        -- TEST 14: INVALID READ ADDRESS 2704
        ------------------------------------------------------------
        test_phase <= 14;

        fmap_re <= '1';

        set_address(2704);

        clock_tick;


        assert fmap_rd_valid = '0'

            report "FAIL: Invalid address 2704 should not be valid"

            severity failure;


        assert fmap_rd_data = to_signed(0, ACC_WIDTH)

            report "FAIL: Invalid read should return zero"

            severity failure;


        report "PASS: Invalid read address 2704 rejected"

            severity note;


        ------------------------------------------------------------
        -- TEST 15: INVALID WRITE ADDRESS 2704
        ------------------------------------------------------------
        test_phase <= 15;

        fmap_re <= '0';
        fmap_we <= '1';

        set_address(2704);

        fmap_wr_data <= x"12345678";

        clock_tick;


        report "PASS: Invalid write address 2704 ignored"

            severity note;


        ------------------------------------------------------------
        -- TEST 16: VERIFY LAST VALID ADDRESS NOT CORRUPTED
        ------------------------------------------------------------
        test_phase <= 16;

        fmap_we <= '0';
        fmap_re <= '1';

        set_address(2703);

        clock_tick;


        assert fmap_rd_valid = '1'

            report "FAIL: Last valid address should remain readable"

            severity failure;


        assert fmap_rd_data = EXPECTED_DATA(5)

            report "FAIL: Invalid write corrupted last valid address"

            severity failure;


        report "PASS: Valid data preserved after invalid write"

            severity note;


        ------------------------------------------------------------
        -- TEST COMPLETED
        ------------------------------------------------------------
        test_phase <= 17;

        fmap_re <= '0';

        report "SUCCESS: FMAP_RAM verification passed!"

            severity note;


        wait;

    end process;

end architecture sim;
