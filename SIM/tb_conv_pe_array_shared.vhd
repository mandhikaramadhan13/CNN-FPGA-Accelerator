-- ============================================================================
-- Testbench : tb_conv_pe_array_shared
-- Purpose   : Verify four physical MAC PEs and PE0 reuse between CONV and FC.
--
-- Tests:
--   1. Reset all four PE accumulators.
--   2. CONV mode: load four biases and execute one MAC on all four PEs.
--   3. Hold behavior when no MAC control is asserted.
--   4. FC mode: reload PE0 with FC bias and run sequential FC MAC operations.
--   5. Confirm PE1..PE3 are held and do not execute MAC during FC mode.
--   6. Clear PE0 only while in FC mode; PE1..PE3 remain unchanged.
--
-- This test intentionally verifies the shared physical PE architecture used
-- by Stage 6. The standalone fc_engine.vhd remains a Stage 5 arithmetic unit
-- test wrapper and must NOT be instantiated together with this PE array in the
-- final cnn_top, otherwise a fifth physical MAC PE would be inferred.
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

use work.cnn_pkg.all;

entity tb_conv_pe_array_shared is
end entity tb_conv_pe_array_shared;

architecture sim of tb_conv_pe_array_shared is
    constant CLK_PERIOD : time := 20 ns;

    signal clk   : std_logic := '0';
    signal rst_n : std_logic := '0';
    signal sim_done : std_logic := '0';

    signal clr_acc_i   : std_logic := '0';
    signal load_bias_i : std_logic := '0';
    signal mac_en_i    : std_logic := '0';

    signal pixel_i         : pixel_t := (others => '0');
    signal packed_weight_i : std_logic_vector(31 downto 0) := (others => '0');
    signal bias_array_i    : acc_array_t(0 to CONV_FILTERS - 1) := (others => (others => '0'));

    signal fc_mode_i    : std_logic := '0';
    signal fc_feature_i : pixel_t := (others => '0');
    signal fc_weight_i  : weight_t := (others => '0');
    signal fc_bias_i    : bias_t := (others => '0');

    signal acc_array_o : acc_array_t(0 to CONV_FILTERS - 1);
    signal test_step   : natural range 0 to 7 := 0;
    signal tb_done     : std_logic := '0';
begin
    clock_gen : process
    begin
        while sim_done = '0' loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            if sim_done = '0' then
                clk <= '1';
                wait for CLK_PERIOD / 2;
            end if;
        end loop;
        clk <= '0';
        wait;
    end process;

    DUT : entity work.conv_pe_array
        port map (
            clk             => clk,
            rst_n           => rst_n,
            clr_acc_i       => clr_acc_i,
            load_bias_i     => load_bias_i,
            mac_en_i        => mac_en_i,
            pixel_i         => pixel_i,
            packed_weight_i => packed_weight_i,
            bias_array_i    => bias_array_i,
            fc_mode_i       => fc_mode_i,
            fc_feature_i    => fc_feature_i,
            fc_weight_i     => fc_weight_i,
            fc_bias_i       => fc_bias_i,
            acc_array_o     => acc_array_o
        );

    stimulus : process
    begin
        report "TB START: shared four-PE CONV/FC reuse" severity note;

        -- Reset all four physical MAC PE registers.
        rst_n <= '0';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        for i in 0 to CONV_FILTERS - 1 loop
            assert acc_array_o(i) = to_signed(0, ACC_WIDTH)
                report "FAIL: PE reset, index=" & integer'image(i)
                severity failure;
        end loop;
        report "PASS: all four PE accumulators reset" severity note;

        -- CONV mode: four biases, shared pixel=5, weights=(2,-3,4,-5).
        wait until falling_edge(clk);
        rst_n <= '1';
        fc_mode_i <= '0';
        pixel_i <= to_unsigned(5, PIXEL_WIDTH);
        packed_weight_i <= x"FB04FD02";
        bias_array_i(0) <= to_signed(10, ACC_WIDTH);
        bias_array_i(1) <= to_signed(20, ACC_WIDTH);
        bias_array_i(2) <= to_signed(30, ACC_WIDTH);
        bias_array_i(3) <= to_signed(40, ACC_WIDTH);
        load_bias_i <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert acc_array_o(0) = to_signed(10, ACC_WIDTH) and
               acc_array_o(1) = to_signed(20, ACC_WIDTH) and
               acc_array_o(2) = to_signed(30, ACC_WIDTH) and
               acc_array_o(3) = to_signed(40, ACC_WIDTH)
            report "FAIL: CONV bias loading" severity failure;
        report "PASS: CONV mode loads four independent biases" severity note;

        -- One convolution MAC on all four PEs.
        wait until falling_edge(clk);
        load_bias_i <= '0';
        mac_en_i <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert acc_array_o(0) = to_signed(20, ACC_WIDTH) and
               acc_array_o(1) = to_signed(5, ACC_WIDTH) and
               acc_array_o(2) = to_signed(50, ACC_WIDTH) and
               acc_array_o(3) = to_signed(15, ACC_WIDTH)
            report "FAIL: four parallel CONV MAC results" severity failure;
        report "PASS: four PEs execute convolution MAC in parallel" severity note;

        -- Hold all accumulators when no control is active.
        wait until falling_edge(clk);
        mac_en_i <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert acc_array_o(0) = to_signed(20, ACC_WIDTH) and
               acc_array_o(1) = to_signed(5, ACC_WIDTH) and
               acc_array_o(2) = to_signed(50, ACC_WIDTH) and
               acc_array_o(3) = to_signed(15, ACC_WIDTH)
            report "FAIL: accumulator hold" severity failure;
        report "PASS: all PE accumulators hold when idle" severity note;

        -- FC mode: PE0 is reloaded with FC bias. Other PEs must hold.
        wait until falling_edge(clk);
        fc_mode_i <= '1';
        fc_feature_i <= to_unsigned(2, PIXEL_WIDTH);
        fc_weight_i <= to_signed(-3, WEIGHT_WIDTH);
        fc_bias_i <= to_signed(1000, ACC_WIDTH);
        load_bias_i <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert acc_array_o(0) = to_signed(1000, ACC_WIDTH)
            report "FAIL: PE0 FC bias load" severity failure;
        assert acc_array_o(1) = to_signed(5, ACC_WIDTH) and
               acc_array_o(2) = to_signed(50, ACC_WIDTH) and
               acc_array_o(3) = to_signed(15, ACC_WIDTH)
            report "FAIL: PE1..PE3 changed during FC bias load" severity failure;
        report "PASS: FC bias loads PE0 only" severity note;

        -- FC dot product: (2 * -3) + (4 * 5) + (1 * -8) = -6 + 20 - 8 = 6.
        -- Starting from bias 1000, final PE0 accumulator must be 1006.
        wait until falling_edge(clk);
        load_bias_i <= '0';
        mac_en_i <= '1';
        fc_feature_i <= to_unsigned(2, PIXEL_WIDTH);
        fc_weight_i <= to_signed(-3, WEIGHT_WIDTH);
        wait until rising_edge(clk);

        wait until falling_edge(clk);
        fc_feature_i <= to_unsigned(4, PIXEL_WIDTH);
        fc_weight_i <= to_signed(5, WEIGHT_WIDTH);
        wait until rising_edge(clk);

        wait until falling_edge(clk);
        fc_feature_i <= to_unsigned(1, PIXEL_WIDTH);
        fc_weight_i <= to_signed(-8, WEIGHT_WIDTH);
        wait until rising_edge(clk);
        wait for 1 ns;

        assert acc_array_o(0) = to_signed(1006, ACC_WIDTH)
            report "FAIL: FC dot-product on shared PE0" severity failure;
        assert acc_array_o(1) = to_signed(5, ACC_WIDTH) and
               acc_array_o(2) = to_signed(50, ACC_WIDTH) and
               acc_array_o(3) = to_signed(15, ACC_WIDTH)
            report "FAIL: PE1..PE3 executed during FC mode" severity failure;
        report "PASS: FC MAC uses PE0 only; PE1..PE3 remain held" severity note;

        -- Clear in FC mode must clear PE0 only.
        wait until falling_edge(clk);
        mac_en_i <= '0';
        clr_acc_i <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert acc_array_o(0) = to_signed(0, ACC_WIDTH)
            report "FAIL: FC-mode clear did not clear PE0" severity failure;
        assert acc_array_o(1) = to_signed(5, ACC_WIDTH) and
               acc_array_o(2) = to_signed(50, ACC_WIDTH) and
               acc_array_o(3) = to_signed(15, ACC_WIDTH)
            report "FAIL: FC-mode clear changed PE1..PE3" severity failure;
        report "PASS: FC-mode clear affects PE0 only" severity note;

        wait until falling_edge(clk);
        clr_acc_i <= '0';
        test_step <= 7;
        tb_done <= '1';
        sim_done <= '1';
        wait for 1 ns;
        report "ALL SHARED PE REUSE TESTS PASSED" severity note;
        report "SIMULATION FINISHED AT " & time'image(now) severity note;
        finish;
        wait;
    end process;
end architecture sim;
