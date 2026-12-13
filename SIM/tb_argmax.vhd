-- ============================================================================
-- Testbench   : tb_argmax
-- Project     : CNN Accelerator - EL2102 Digital Systems
-- Description : Self-checking unit test for the sequential Argmax module.
--
-- IMPORTANT SIMULATION FIX:
--   The previous testbench ended with WAIT while its clock generator ran
--   forever. Therefore `run -all` never returned, even though all PASS
--   messages had already been printed. This version uses tb_done to stop
--   the clock generator and allow the simulator to finish naturally.
--
-- Tests:
--   1. Active-low synchronous reset.
--   2. Explicit argmax initialization.
--   3. Signed negative/positive comparisons.
--   4. Strict-greater-than tie-breaking.
--   5. Disabled comparator holds state.
--   6. Invalid class indices 10..15 are ignored.
--   7. All-negative logits.
--   8. Signed INT32 minimum/maximum boundaries.
--   9. argmax_init_i priority over argmax_en_i.
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity tb_argmax is
end entity tb_argmax;

architecture sim of tb_argmax is
    constant CLK_PERIOD : time := 20 ns;
    constant LOGIT_MIN  : logit_t := x"80000000";
    constant LOGIT_MAX  : logit_t := x"7FFFFFFF";

    signal clk             : std_logic := '0';
    signal rst_n           : std_logic := '0';
    signal argmax_init_i   : std_logic := '0';
    signal argmax_en_i     : std_logic := '0';
    signal current_logit_i : logit_t := (others => '0');
    signal class_idx_i     : fc_bias_addr_t := (others => '0');
    signal best_class_o    : std_logic_vector(3 downto 0);
    signal max_logit_o     : logit_t;

    -- Testbench housekeeping signals, useful in the waveform window.
    signal tb_done  : std_logic := '0';
    signal test_step : natural range 0 to 9 := 0;
begin
    --------------------------------------------------------------------------
    -- Finite clock generator.
    -- It stops after the stimulus process asserts tb_done.
    --------------------------------------------------------------------------
    clock_gen : process
    begin
        while tb_done = '0' loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;

        clk <= '0';
        wait;
    end process clock_gen;

    --------------------------------------------------------------------------
    -- Device Under Test
    --------------------------------------------------------------------------
    DUT : entity work.argmax
        port map (
            clk             => clk,
            rst_n           => rst_n,
            argmax_init_i   => argmax_init_i,
            argmax_en_i     => argmax_en_i,
            current_logit_i => current_logit_i,
            class_idx_i     => class_idx_i,
            best_class_o    => best_class_o,
            max_logit_o     => max_logit_o
        );

    --------------------------------------------------------------------------
    -- Stimulus and self-checking assertions
    --------------------------------------------------------------------------
    stimulus : process
        procedure clock_and_check is
        begin
            wait until rising_edge(clk);
            wait for 1 ns; -- allow registered DUT outputs to settle
        end procedure;

        procedure check_result(
            constant expected_class : in natural;
            constant expected_logit : in logit_t;
            constant test_name      : in string
        ) is
        begin
            assert best_class_o = std_logic_vector(to_unsigned(expected_class, 4))
                report "FAIL: " & test_name & " - best_class mismatch"
                severity failure;

            assert max_logit_o = expected_logit
                report "FAIL: " & test_name & " - max_logit mismatch"
                severity failure;

            report "PASS: " & test_name severity note;
        end procedure;
    begin
        report "TB START: Argmax unit test" severity note;

        ----------------------------------------------------------------------
        -- 1. Active-low synchronous reset
        ----------------------------------------------------------------------
        test_step <= 1;
        rst_n <= '0';
        argmax_init_i <= '0';
        argmax_en_i <= '0';
        current_logit_i <= to_signed(123, LOGIT_WIDTH);
        class_idx_i <= to_unsigned(3, class_idx_i'length);
        clock_and_check;
        check_result(0, LOGIT_MIN, "reset initializes Argmax");

        ----------------------------------------------------------------------
        -- 2. Explicit Argmax initialization, independent of MAC clear
        ----------------------------------------------------------------------
        test_step <= 2;
        rst_n <= '1';
        argmax_init_i <= '1';
        argmax_en_i <= '0';
        clock_and_check;
        check_result(0, LOGIT_MIN, "argmax_init initializes registers");
        argmax_init_i <= '0';

        ----------------------------------------------------------------------
        -- 3. Positive/negative values and tie-breaking in ascending order
        --    class 0: -10, class 1: 25, class 2: 25, class 3: 24
        --    Expected winner: class 1.
        ----------------------------------------------------------------------
        test_step <= 3;
        argmax_en_i <= '1';

        class_idx_i <= to_unsigned(0, class_idx_i'length);
        current_logit_i <= to_signed(-10, LOGIT_WIDTH);
        clock_and_check;
        check_result(0, to_signed(-10, LOGIT_WIDTH), "negative logit accepted");

        class_idx_i <= to_unsigned(1, class_idx_i'length);
        current_logit_i <= to_signed(25, LOGIT_WIDTH);
        clock_and_check;
        check_result(1, to_signed(25, LOGIT_WIDTH), "larger logit updates winner");

        class_idx_i <= to_unsigned(2, class_idx_i'length);
        current_logit_i <= to_signed(25, LOGIT_WIDTH);
        clock_and_check;
        check_result(1, to_signed(25, LOGIT_WIDTH), "equal logit preserves lower class");

        class_idx_i <= to_unsigned(3, class_idx_i'length);
        current_logit_i <= to_signed(24, LOGIT_WIDTH);
        clock_and_check;
        check_result(1, to_signed(25, LOGIT_WIDTH), "smaller logit does not update");

        ----------------------------------------------------------------------
        -- 4. Disabled comparator must hold the current result
        ----------------------------------------------------------------------
        test_step <= 4;
        argmax_en_i <= '0';
        class_idx_i <= to_unsigned(4, class_idx_i'length);
        current_logit_i <= to_signed(1000, LOGIT_WIDTH);
        clock_and_check;
        check_result(1, to_signed(25, LOGIT_WIDTH), "disabled enable holds result");

        ----------------------------------------------------------------------
        -- 5. Invalid class address must be ignored
        ----------------------------------------------------------------------
        test_step <= 5;
        argmax_en_i <= '1';
        class_idx_i <= to_unsigned(15, class_idx_i'length);
        current_logit_i <= to_signed(2000, LOGIT_WIDTH);
        clock_and_check;
        check_result(1, to_signed(25, LOGIT_WIDTH), "invalid class index ignored");

        ----------------------------------------------------------------------
        -- 6. Reinitialize, then verify all-negative values and tie behavior
        ----------------------------------------------------------------------
        test_step <= 6;
        argmax_init_i <= '1';
        argmax_en_i <= '0';
        clock_and_check;
        check_result(0, LOGIT_MIN, "reinitialize before negative-only test");
        argmax_init_i <= '0';
        argmax_en_i <= '1';

        class_idx_i <= to_unsigned(0, class_idx_i'length);
        current_logit_i <= to_signed(-100, LOGIT_WIDTH);
        clock_and_check;
        check_result(0, to_signed(-100, LOGIT_WIDTH), "all-negative class 0");

        class_idx_i <= to_unsigned(1, class_idx_i'length);
        current_logit_i <= to_signed(-20, LOGIT_WIDTH);
        clock_and_check;
        check_result(1, to_signed(-20, LOGIT_WIDTH), "all-negative maximum");

        class_idx_i <= to_unsigned(2, class_idx_i'length);
        current_logit_i <= to_signed(-50, LOGIT_WIDTH);
        clock_and_check;
        check_result(1, to_signed(-20, LOGIT_WIDTH), "all-negative smaller value");

        class_idx_i <= to_unsigned(3, class_idx_i'length);
        current_logit_i <= to_signed(-20, LOGIT_WIDTH);
        clock_and_check;
        check_result(1, to_signed(-20, LOGIT_WIDTH), "all-negative tie keeps earlier class");

        ----------------------------------------------------------------------
        -- 7. Signed INT32 boundaries
        ----------------------------------------------------------------------
        test_step <= 7;
        argmax_init_i <= '1';
        argmax_en_i <= '0';
        clock_and_check;
        check_result(0, LOGIT_MIN, "initialize for signed-boundary test");
        argmax_init_i <= '0';
        argmax_en_i <= '1';

        class_idx_i <= to_unsigned(0, class_idx_i'length);
        current_logit_i <= LOGIT_MIN;
        clock_and_check;
        check_result(0, LOGIT_MIN, "INT32 minimum remains default class 0");

        class_idx_i <= to_unsigned(1, class_idx_i'length);
        current_logit_i <= LOGIT_MAX;
        clock_and_check;
        check_result(1, LOGIT_MAX, "INT32 maximum updates winner");

        ----------------------------------------------------------------------
        -- 8. Initialization has priority over comparison enable
        ----------------------------------------------------------------------
        test_step <= 8;
        argmax_init_i <= '1';
        argmax_en_i <= '1';
        class_idx_i <= to_unsigned(7, class_idx_i'length);
        current_logit_i <= LOGIT_MAX;
        clock_and_check;
        check_result(0, LOGIT_MIN, "argmax_init priority over argmax_en");

        ----------------------------------------------------------------------
        -- Finish: stop future clock transitions so `run -all` terminates.
        ----------------------------------------------------------------------
        test_step <= 9;
        argmax_init_i <= '0';
        argmax_en_i <= '0';
        tb_done <= '1';

        report "====================================================" severity note;
        report "ALL ARGMAX UNIT TESTS PASSED" severity note;
        report "TB FINISHED: clock generator stopping" severity note;
        report "====================================================" severity note;

        wait for CLK_PERIOD;
        wait;
    end process stimulus;
end architecture sim;
