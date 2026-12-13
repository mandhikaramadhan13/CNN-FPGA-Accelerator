
-- ============================================================================
-- Testbench   : tb_sevenseg_decoder
-- Project     : CNN Accelerator - EL2102 Digital Systems
-- Description : Self-checking testbench for DE1 active-low HEX0 decoder.
--
-- Tests:
--   1. Valid BCD digits 0..9
--   2. Invalid BCD codes 10..15
--
-- Simulation ends explicitly using std.env.stop.
-- No clock is required because the DUT is combinational.
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_sevenseg_decoder is
end entity tb_sevenseg_decoder;

architecture sim of tb_sevenseg_decoder is

    subtype seg_pattern_t is std_logic_vector(6 downto 0);

    type pattern_array_t is array (natural range <>) of seg_pattern_t;

    constant EXPECTED_DIGITS : pattern_array_t(0 to 9) := (
        "1000000", -- 0
        "1111001", -- 1
        "0100100", -- 2
        "0110000", -- 3
        "0011001", -- 4
        "0010010", -- 5
        "0000010", -- 6
        "1111000", -- 7
        "0000000", -- 8
        "0010000"  -- 9
    );

    constant BLANK_PATTERN : seg_pattern_t := "1111111";

    signal best_class_i : std_logic_vector(3 downto 0) := (others => '0');
    signal hex0_o       : std_logic_vector(6 downto 0);

    signal test_step : natural range 0 to 16 := 0;
    signal tb_done   : std_logic := '0';

begin

    ---------------------------------------------------------------------------
    -- Device Under Test
    ---------------------------------------------------------------------------

    DUT : entity work.sevenseg_decoder
        port map (
            best_class_i => best_class_i,
            hex0_o       => hex0_o
        );

    ---------------------------------------------------------------------------
    -- Test Procedure
    ---------------------------------------------------------------------------

    stimulus : process
    begin

        report "========================================" severity note;
        report "TB START: Seven Segment Decoder" severity note;
        report "========================================" severity note;

        -----------------------------------------------------------------------
        -- TEST 1: Valid BCD digits 0 to 9
        -----------------------------------------------------------------------

        for digit in 0 to 9 loop

            test_step <= digit;

            best_class_i <=
                std_logic_vector(to_unsigned(digit, 4));

            wait for 10 ns;

            assert hex0_o = EXPECTED_DIGITS(digit)
                report "FAIL: Incorrect HEX0 pattern for digit "
                       & integer'image(digit)
                severity failure;

            report "PASS: Digit " & integer'image(digit)
                severity note;

        end loop;

        -----------------------------------------------------------------------
        -- TEST 2: Invalid BCD inputs 10 to 15
        -----------------------------------------------------------------------

        for code in 10 to 15 loop

            test_step <= code;

            best_class_i <=
                std_logic_vector(to_unsigned(code, 4));

            wait for 10 ns;

            assert hex0_o = BLANK_PATTERN
                report "FAIL: Invalid BCD code "
                       & integer'image(code)
                       & " did not blank HEX0"
                severity failure;

            report "PASS: Invalid BCD code "
                   & integer'image(code)
                   & " blanks HEX0"
                severity note;

        end loop;

        -----------------------------------------------------------------------
        -- TEST COMPLETE
        -----------------------------------------------------------------------

        test_step <= 16;
        tb_done   <= '1';

        -- Allow final signal assignments to propagate.
        wait for 1 ns;

        report "========================================" severity note;
        report "ALL SEVEN SEGMENT DECODER TESTS PASSED"
            severity note;
        report "SIMULATION FINISHED AT " &
               time'image(now)
            severity note;
        report "========================================" severity note;

        -- Explicitly stop ModelSim/Questa.
        stop;

        wait;

    end process stimulus;

end architecture sim;
