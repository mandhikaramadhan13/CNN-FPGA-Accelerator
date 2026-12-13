
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_conv_weight_rom is
end entity tb_conv_weight_rom;


architecture sim of tb_conv_weight_rom is

    ----------------------------------------------------------------
    -- CLOCK
    ----------------------------------------------------------------
    signal clk : std_logic := '0';


    ----------------------------------------------------------------
    -- TEST PHASE
    ----------------------------------------------------------------
    signal test_phase : integer := 0;


    ----------------------------------------------------------------
    -- ROM INPUT
    ----------------------------------------------------------------
    signal conv_w_re : std_logic := '0';

    signal conv_w_addr : conv_weight_addr_t :=
        (others => '0');


    ----------------------------------------------------------------
    -- ROM OUTPUT
    ----------------------------------------------------------------
    signal conv_w_data : std_logic_vector(31 downto 0);

    signal conv_w_valid : std_logic;


    ----------------------------------------------------------------
    -- FOUR SIGNED FILTER WEIGHTS
    ----------------------------------------------------------------
    signal filter0_weight : weight_t;
    signal filter1_weight : weight_t;
    signal filter2_weight : weight_t;
    signal filter3_weight : weight_t;


    ----------------------------------------------------------------
    -- EXPECTED ROM DATA
    ----------------------------------------------------------------
    type expected_rom_t is array (
        0 to CONV_KERNEL_ELEMS - 1
    ) of std_logic_vector(31 downto 0);


    constant EXPECTED_WORDS : expected_rom_t := (

        0 => x"2481BD28",
        1 => x"4ACEEE40",
        2 => x"E82730DB",

        3 => x"C7C12913",
        4 => x"4B284F35",
        5 => x"2E184622",

        6 => x"8E3A1004",
        7 => x"19512018",
        8 => x"42201234"

    );


    ----------------------------------------------------------------
    -- EXPECTED SIGNED WEIGHTS FOR EACH FILTER
    ----------------------------------------------------------------
    type expected_byte_array_t is array (
        0 to CONV_KERNEL_ELEMS - 1
    ) of integer;


    constant EXPECTED_F0 : expected_byte_array_t := (
        40, 64, -37, 19, 53, 34, 4, 24, 52
    );

    constant EXPECTED_F1 : expected_byte_array_t := (
        -67, -18, 48, 41, 79, 70, 16, 32, 18
    );

    constant EXPECTED_F2 : expected_byte_array_t := (
        -127, -50, 39, -63, 40, 24, 58, 81, 32
    );

    constant EXPECTED_F3 : expected_byte_array_t := (
        36, 74, -24, -57, 75, 46, -114, 25, 66
    );


begin

    ----------------------------------------------------------------
    -- CLOCK GENERATION: 50 MHz
    ----------------------------------------------------------------
    clk <= not clk after 10 ns;


    ----------------------------------------------------------------
    -- DEVICE UNDER TEST
    ----------------------------------------------------------------
    DUT: entity work.conv_weight_rom

        port map (

            clk          => clk,

            conv_w_re    => conv_w_re,
            conv_w_addr  => conv_w_addr,

            conv_w_data  => conv_w_data,
            conv_w_valid => conv_w_valid

        );


    ----------------------------------------------------------------
    -- SPLIT PACKED WORD INTO FOUR FILTER WEIGHTS
    ----------------------------------------------------------------
    filter0_weight <= signed(conv_w_data(7 downto 0));

    filter1_weight <= signed(conv_w_data(15 downto 8));

    filter2_weight <= signed(conv_w_data(23 downto 16));

    filter3_weight <= signed(conv_w_data(31 downto 24));


    ----------------------------------------------------------------
    -- TEST PROCESS
    ----------------------------------------------------------------
    stim_proc: process

        procedure clock_tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;

    begin

        ------------------------------------------------------------
        -- TEST 1 TO 9: READ ALL ROM ADDRESSES
        ------------------------------------------------------------
        for i in 0 to CONV_KERNEL_ELEMS - 1 loop

            test_phase <= i + 1;

            conv_w_re <= '1';

            conv_w_addr <= to_unsigned(
                i,
                CONV_W_ADDR_WIDTH
            );

            clock_tick;


            --------------------------------------------------------
            -- CHECK READ VALID
            --------------------------------------------------------
            assert conv_w_valid = '1'

                report "FAIL: ROM valid at address "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK COMPLETE 32-BIT WORD
            --------------------------------------------------------
            assert conv_w_data = EXPECTED_WORDS(i)

                report "FAIL: ROM word mismatch at address "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK FILTER 0
            --------------------------------------------------------
            assert filter0_weight =
                to_signed(EXPECTED_F0(i), WEIGHT_WIDTH)

                report "FAIL: Filter 0 weight mismatch at address "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK FILTER 1
            --------------------------------------------------------
            assert filter1_weight =
                to_signed(EXPECTED_F1(i), WEIGHT_WIDTH)

                report "FAIL: Filter 1 weight mismatch at address "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK FILTER 2
            --------------------------------------------------------
            assert filter2_weight =
                to_signed(EXPECTED_F2(i), WEIGHT_WIDTH)

                report "FAIL: Filter 2 weight mismatch at address "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK FILTER 3
            --------------------------------------------------------
            assert filter3_weight =
                to_signed(EXPECTED_F3(i), WEIGHT_WIDTH)

                report "FAIL: Filter 3 weight mismatch at address "
                    & integer'image(i)

                severity failure;


            report "PASS: ROM address "
                & integer'image(i)
                & " and all four filter weights matched"

                severity note;

        end loop;


        ------------------------------------------------------------
        -- TEST 10: READ DISABLED
        ------------------------------------------------------------
        test_phase <= 10;

        conv_w_re <= '0';

        clock_tick;


        assert conv_w_valid = '0'

            report "FAIL: ROM valid should be zero"

            severity failure;


        assert conv_w_data = EXPECTED_WORDS(8)

            report "FAIL: ROM output should hold previous data"

            severity failure;


        report "PASS: ROM read disabled"

            severity note;


        ------------------------------------------------------------
        -- TEST 11: INVALID ADDRESS 9
        ------------------------------------------------------------
        test_phase <= 11;

        conv_w_re <= '1';

        conv_w_addr <= to_unsigned(
            9,
            CONV_W_ADDR_WIDTH
        );

        clock_tick;


        assert conv_w_valid = '0'

            report "FAIL: Invalid address 9 should not be valid"

            severity failure;


        assert conv_w_data = x"00000000"

            report "FAIL: Invalid address 9 should return zero"

            severity failure;


        report "PASS: Invalid address 9 rejected"

            severity note;


        ------------------------------------------------------------
        -- TEST 12: INVALID ADDRESS 15
        ------------------------------------------------------------
        test_phase <= 12;

        conv_w_addr <= to_unsigned(
            15,
            CONV_W_ADDR_WIDTH
        );

        clock_tick;


        assert conv_w_valid = '0'

            report "FAIL: Invalid address 15 should not be valid"

            severity failure;


        assert conv_w_data = x"00000000"

            report "FAIL: Invalid address 15 should return zero"

            severity failure;


        report "PASS: Invalid address 15 rejected"

            severity note;


        ------------------------------------------------------------
        -- TEST COMPLETED
        ------------------------------------------------------------
        test_phase <= 13;

        conv_w_re <= '0';


        report "SUCCESS: CONV_WEIGHT_ROM verification passed!"

            severity note;


        wait;

    end process;

end architecture sim;
