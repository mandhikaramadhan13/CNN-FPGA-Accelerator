
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_conv_bias_rom is
end entity tb_conv_bias_rom;


architecture sim of tb_conv_bias_rom is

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
    signal conv_b_re : std_logic := '0';

    signal conv_b_addr : conv_bias_addr_t :=
        (others => '0');


    ----------------------------------------------------------------
    -- ROM OUTPUT
    ----------------------------------------------------------------
    signal conv_b_data : bias_t;

    signal conv_b_valid : std_logic;


    ----------------------------------------------------------------
    -- EXPECTED ROM DATA
    ----------------------------------------------------------------
    type expected_hex_t is array (
        0 to CONV_FILTERS - 1
    ) of std_logic_vector(31 downto 0);


    constant EXPECTED_HEX : expected_hex_t := (

        0 => x"FFFFFC58",
        1 => x"FFFFFFA0",
        2 => x"00001D30",
        3 => x"00000910"

    );


    ----------------------------------------------------------------
    -- EXPECTED SIGNED BIAS VALUES
    ----------------------------------------------------------------
    type expected_bias_t is array (
        0 to CONV_FILTERS - 1
    ) of integer;


    constant EXPECTED_BIAS : expected_bias_t := (

        0 => -936,
        1 => -96,
        2 => 7472,
        3 => 2320

    );


begin

    ----------------------------------------------------------------
    -- CLOCK GENERATION: 50 MHz
    ----------------------------------------------------------------
    clk <= not clk after 10 ns;


    ----------------------------------------------------------------
    -- DEVICE UNDER TEST
    ----------------------------------------------------------------
    DUT: entity work.conv_bias_rom

        port map (

            clk          => clk,

            conv_b_re    => conv_b_re,
            conv_b_addr  => conv_b_addr,

            conv_b_data  => conv_b_data,
            conv_b_valid => conv_b_valid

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

    begin

        ------------------------------------------------------------
        -- TEST 1 TO 4: READ ALL BIAS ADDRESSES
        ------------------------------------------------------------
        for i in 0 to CONV_FILTERS - 1 loop

            test_phase <= i + 1;

            conv_b_re <= '1';

            conv_b_addr <= to_unsigned(
                i,
                CONV_B_ADDR_WIDTH
            );

            clock_tick;


            --------------------------------------------------------
            -- CHECK READ VALID
            --------------------------------------------------------
            assert conv_b_valid = '1'

                report "FAIL: Bias ROM valid at address "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK RAW 32-BIT DATA
            --------------------------------------------------------
            assert std_logic_vector(conv_b_data) =
                EXPECTED_HEX(i)

                report "FAIL: Bias ROM hex mismatch at address "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK SIGNED INTEGER VALUE
            --------------------------------------------------------
            assert conv_b_data =
                to_signed(EXPECTED_BIAS(i), ACC_WIDTH)

                report "FAIL: Signed bias mismatch at address "
                    & integer'image(i)

                severity failure;


            report "PASS: Bias address "
                & integer'image(i)
                & " data matched, signed value = "
                & integer'image(EXPECTED_BIAS(i))

                severity note;

        end loop;


        ------------------------------------------------------------
        -- TEST 5: READ ENABLE DISABLED
        ------------------------------------------------------------
        test_phase <= 5;

        conv_b_re <= '0';

        clock_tick;


        assert conv_b_valid = '0'

            report "FAIL: Bias ROM valid should be zero"

            severity failure;


        -- Output must hold the last valid bias
        assert std_logic_vector(conv_b_data) =
            EXPECTED_HEX(3)

            report "FAIL: Bias ROM output should hold previous data"

            severity failure;


        report "PASS: Bias ROM read disabled"

            severity note;


        ------------------------------------------------------------
        -- TEST COMPLETED
        ------------------------------------------------------------
        test_phase <= 6;


        report "SUCCESS: CONV_BIAS_ROM verification passed!"

            severity note;


        wait;

    end process;

end architecture sim;
