-- ============================================================================
-- Testbench : tb_cnn_datapath
-- Project   : CNN Accelerator - EL2102 Sistem Digital
-- Purpose   : Verify integrated datapath composition before controller FSM.
--
-- This is NOT the full system testbench. Memory outputs are driven by the TB
-- to emulate the already-verified one-cycle memory response at the datapath
-- boundary. The controller and address/valid pipeline are implemented later.
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity tb_cnn_datapath is
end entity tb_cnn_datapath;

architecture sim of tb_cnn_datapath is

    constant CLK_PERIOD : time := 20 ns;

    signal clk   : std_logic := '0';
    signal rst_n : std_logic := '0';
    signal tb_done : std_logic := '0';

    -- CONV bias register interface
    signal bias_load_en_i : std_logic := '0';
    signal bias_idx_i     : conv_bias_addr_t := (others => '0');
    signal conv_b_data_i  : bias_t := (others => '0');

    -- Shared PE controls
    signal clr_acc_i   : std_logic := '0';
    signal load_bias_i : std_logic := '0';
    signal mac_en_i    : std_logic := '0';
    signal fc_mode_i   : std_logic := '0';

    -- CONV operands
    signal img_rd_data_i : pixel_t := (others => '0');
    signal conv_w_data_i : std_logic_vector(31 downto 0) := (others => '0');

    -- ReLU / FMAP write-back
    signal relu_en_i : std_logic := '0';
    signal ch_sel_i  : unsigned(1 downto 0) := (others => '0');

    -- Pooling / requantization
    signal fmap_rd_data_i : fmap_t := (others => '0');
    signal pool_en_i      : std_logic := '0';
    signal pool_first_i   : std_logic := '0';
    signal requant_en_i   : std_logic := '0';

    -- FC operands
    signal pool_rd_data_i : pool_t := (others => '0');
    signal fc_w_data_i    : weight_t := (others => '0');
    signal fc_b_data_i    : bias_t := (others => '0');

    -- Argmax / output latch controls
    signal argmax_init_i  : std_logic := '0';
    signal argmax_en_i    : std_logic := '0';
    signal class_idx_i    : fc_bias_addr_t := (others => '0');
    signal out_latch_en_i : std_logic := '0';

    -- Datapath outputs
    signal fmap_wr_data_o : fmap_t;
    signal pool_wr_data_o : pool_t;
    signal pe_acc_array_o : acc_array_t(0 to CONV_FILTERS - 1);
    signal pool_max_o     : fmap_t;
    signal current_logit_o : logit_t;
    signal argmax_best_class_o : std_logic_vector(3 downto 0);
    signal argmax_max_logit_o  : logit_t;
    signal display_class_o : std_logic_vector(3 downto 0);
    signal hex0_o : std_logic_vector(6 downto 0);

begin

    --------------------------------------------------------------------------
    -- CLOCK: stops toggling once all checks have completed.
    --------------------------------------------------------------------------
    clk_gen : process
    begin
        while tb_done = '0' loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            exit when tb_done = '1';
            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        clk <= '0';
        wait;
    end process;

    --------------------------------------------------------------------------
    -- DUT
    --------------------------------------------------------------------------
    DUT : entity work.cnn_datapath
        port map (
            clk                  => clk,
            rst_n                => rst_n,
            bias_load_en_i       => bias_load_en_i,
            bias_idx_i           => bias_idx_i,
            conv_b_data_i        => conv_b_data_i,
            clr_acc_i            => clr_acc_i,
            load_bias_i          => load_bias_i,
            mac_en_i             => mac_en_i,
            fc_mode_i            => fc_mode_i,
            img_rd_data_i        => img_rd_data_i,
            conv_w_data_i        => conv_w_data_i,
            relu_en_i            => relu_en_i,
            ch_sel_i             => ch_sel_i,
            fmap_rd_data_i       => fmap_rd_data_i,
            pool_en_i            => pool_en_i,
            pool_first_i         => pool_first_i,
            requant_en_i         => requant_en_i,
            pool_rd_data_i       => pool_rd_data_i,
            fc_w_data_i          => fc_w_data_i,
            fc_b_data_i          => fc_b_data_i,
            argmax_init_i        => argmax_init_i,
            argmax_en_i          => argmax_en_i,
            class_idx_i          => class_idx_i,
            out_latch_en_i       => out_latch_en_i,
            fmap_wr_data_o       => fmap_wr_data_o,
            pool_wr_data_o       => pool_wr_data_o,
            pe_acc_array_o       => pe_acc_array_o,
            pool_max_o           => pool_max_o,
            current_logit_o      => current_logit_o,
            argmax_best_class_o  => argmax_best_class_o,
            argmax_max_logit_o   => argmax_max_logit_o,
            display_class_o      => display_class_o,
            hex0_o               => hex0_o
        );

    --------------------------------------------------------------------------
    -- STIMULUS / SELF-CHECKING TESTS
    --------------------------------------------------------------------------
    stimulus : process
    begin
        report "==================================================" severity note;
        report "TB START: CNN DATAPATH INTEGRATION" severity note;
        report "==================================================" severity note;

        ----------------------------------------------------------------------
        -- TEST 1: RESET
        ----------------------------------------------------------------------
        rst_n <= '0';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;

        assert pe_acc_array_o(0) = to_signed(0, ACC_WIDTH) and
               pe_acc_array_o(1) = to_signed(0, ACC_WIDTH) and
               pe_acc_array_o(2) = to_signed(0, ACC_WIDTH) and
               pe_acc_array_o(3) = to_signed(0, ACC_WIDTH)
            report "FAIL: PE accumulators did not reset" severity failure;

        assert hex0_o = "1000000"
            report "FAIL: display latch reset pattern is not digit 0" severity failure;

        report "PASS: reset initializes PE bank and display latch" severity note;
        rst_n <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;

        ----------------------------------------------------------------------
        -- TEST 2: LOAD FOUR CONV BIASES INTO LOCAL REGISTERS
        ----------------------------------------------------------------------
        bias_load_en_i <= '1';

        bias_idx_i <= to_unsigned(0, bias_idx_i'length);
        conv_b_data_i <= to_signed(10, ACC_WIDTH);
        wait until rising_edge(clk); wait for 1 ns;

        bias_idx_i <= to_unsigned(1, bias_idx_i'length);
        conv_b_data_i <= to_signed(20, ACC_WIDTH);
        wait until rising_edge(clk); wait for 1 ns;

        bias_idx_i <= to_unsigned(2, bias_idx_i'length);
        conv_b_data_i <= to_signed(30, ACC_WIDTH);
        wait until rising_edge(clk); wait for 1 ns;

        bias_idx_i <= to_unsigned(3, bias_idx_i'length);
        conv_b_data_i <= to_signed(40, ACC_WIDTH);
        wait until rising_edge(clk); wait for 1 ns;

        bias_load_en_i <= '0';

        -- Load the four registered biases into the four physical PEs.
        fc_mode_i <= '0';
        load_bias_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        load_bias_i <= '0';

        assert pe_acc_array_o(0) = to_signed(10, ACC_WIDTH) and
               pe_acc_array_o(1) = to_signed(20, ACC_WIDTH) and
               pe_acc_array_o(2) = to_signed(30, ACC_WIDTH) and
               pe_acc_array_o(3) = to_signed(40, ACC_WIDTH)
            report "FAIL: CONV bias registers were not loaded into PE0..PE3"
            severity failure;

        report "PASS: four CONV bias registers feed four physical PEs" severity note;

        ----------------------------------------------------------------------
        -- TEST 3: FOUR CONVOLUTION MACS IN PARALLEL
        -- Pixel=5; weights PE0..PE3 = 2,-3,4,-5.
        -- Packed bus order is PE3..PE0 = FB 04 FD 02.
        ----------------------------------------------------------------------
        img_rd_data_i <= to_unsigned(5, PIXEL_WIDTH);
        conv_w_data_i <= x"FB04FD02";
        mac_en_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        mac_en_i <= '0';

        assert pe_acc_array_o(0) = to_signed(20, ACC_WIDTH) and
               pe_acc_array_o(1) = to_signed(5, ACC_WIDTH) and
               pe_acc_array_o(2) = to_signed(50, ACC_WIDTH) and
               pe_acc_array_o(3) = to_signed(15, ACC_WIDTH)
            report "FAIL: parallel CONV MAC results are incorrect"
            severity failure;

        report "PASS: four convolution PE results are correct" severity note;

        ----------------------------------------------------------------------
        -- TEST 4: RELU OUTPUT CHANNEL MUX
        ----------------------------------------------------------------------
        relu_en_i <= '1';
        ch_sel_i <= to_unsigned(0, ch_sel_i'length);
        wait for 1 ns;
        assert fmap_wr_data_o = to_signed(20, FMAP_WIDTH)
            report "FAIL: ReLU channel 0 selection" severity failure;

        ch_sel_i <= to_unsigned(1, ch_sel_i'length);
        wait for 1 ns;
        assert fmap_wr_data_o = to_signed(5, FMAP_WIDTH)
            report "FAIL: ReLU channel 1 selection" severity failure;

        ch_sel_i <= to_unsigned(2, ch_sel_i'length);
        wait for 1 ns;
        assert fmap_wr_data_o = to_signed(50, FMAP_WIDTH)
            report "FAIL: ReLU channel 2 selection" severity failure;

        ch_sel_i <= to_unsigned(3, ch_sel_i'length);
        wait for 1 ns;
        assert fmap_wr_data_o = to_signed(15, FMAP_WIDTH)
            report "FAIL: ReLU channel 3 selection" severity failure;

        relu_en_i <= '0';
        report "PASS: ReLU output mux selects PE0..PE3 by channel" severity note;

        ----------------------------------------------------------------------
        -- TEST 5: MAXPOOL 2x2 AND REQUANTIZER PATH
        -- The largest signed fmap value is 40000.
        -- Existing requantizer produces 119 for this value.
        ----------------------------------------------------------------------
        pool_en_i <= '1';
        pool_first_i <= '1';
        fmap_rd_data_i <= to_signed(10000, FMAP_WIDTH);
        wait until rising_edge(clk); wait for 1 ns;

        pool_first_i <= '0';
        fmap_rd_data_i <= to_signed(20000, FMAP_WIDTH);
        wait until rising_edge(clk); wait for 1 ns;

        fmap_rd_data_i <= to_signed(30000, FMAP_WIDTH);
        wait until rising_edge(clk); wait for 1 ns;

        fmap_rd_data_i <= to_signed(40000, FMAP_WIDTH);
        wait until rising_edge(clk); wait for 1 ns;

        pool_en_i <= '0';

        assert pool_max_o = to_signed(40000, FMAP_WIDTH)
            report "FAIL: MaxPool did not retain the largest 2x2 value"
            severity failure;

        requant_en_i <= '1';
        wait for 1 ns;
        assert pool_wr_data_o = to_unsigned(119, POOL_DATA_WIDTH)
            report "FAIL: Requantizer output for pool maximum 40000 is incorrect"
            severity failure;
        requant_en_i <= '0';

        report "PASS: MaxPool and Requantizer datapath path" severity note;

        ----------------------------------------------------------------------
        -- TEST 6: FC REUSES PE0; PE1..PE3 MUST HOLD
        ----------------------------------------------------------------------
        fc_mode_i <= '1';
        clr_acc_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        clr_acc_i <= '0';

        assert pe_acc_array_o(0) = to_signed(0, ACC_WIDTH) and
               pe_acc_array_o(1) = to_signed(5, ACC_WIDTH) and
               pe_acc_array_o(2) = to_signed(50, ACC_WIDTH) and
               pe_acc_array_o(3) = to_signed(15, ACC_WIDTH)
            report "FAIL: FC-mode clear must affect PE0 only"
            severity failure;

        fc_b_data_i <= to_signed(1000, ACC_WIDTH);
        load_bias_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        load_bias_i <= '0';

        pool_rd_data_i <= to_unsigned(2, POOL_DATA_WIDTH);
        fc_w_data_i <= to_signed(-3, WEIGHT_WIDTH);
        mac_en_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;

        pool_rd_data_i <= to_unsigned(4, POOL_DATA_WIDTH);
        fc_w_data_i <= to_signed(5, WEIGHT_WIDTH);
        wait until rising_edge(clk); wait for 1 ns;

        pool_rd_data_i <= to_unsigned(1, POOL_DATA_WIDTH);
        fc_w_data_i <= to_signed(-8, WEIGHT_WIDTH);
        wait until rising_edge(clk); wait for 1 ns;
        mac_en_i <= '0';

        assert current_logit_o = to_signed(1006, LOGIT_WIDTH)
            report "FAIL: shared PE0 FC accumulation expected 1006"
            severity failure;

        assert pe_acc_array_o(1) = to_signed(5, ACC_WIDTH) and
               pe_acc_array_o(2) = to_signed(50, ACC_WIDTH) and
               pe_acc_array_o(3) = to_signed(15, ACC_WIDTH)
            report "FAIL: PE1..PE3 changed during FC operation"
            severity failure;

        report "PASS: FC uses PE0 and preserves PE1..PE3" severity note;

        ----------------------------------------------------------------------
        -- TEST 7: ARGMAX RECEIVES PE0 LOGIT AND APPLIES STRICT GREATER-THAN
        -- Class 0 = -100; class 1 = 20; class 2 = 20 (tie); class 3 = 15.
        -- Expected winner is class 1 (lowest index among equal maxima).
        ----------------------------------------------------------------------
        argmax_init_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        argmax_init_i <= '0';

        -- Class 0: load logit -100, then compare it.
        fc_b_data_i <= to_signed(-100, ACC_WIDTH);
        load_bias_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        load_bias_i <= '0';
        class_idx_i <= to_unsigned(0, class_idx_i'length);
        argmax_en_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        argmax_en_i <= '0';

        assert argmax_best_class_o = "0000" and
               argmax_max_logit_o = to_signed(-100, LOGIT_WIDTH)
            report "FAIL: Argmax did not accept the first negative logit"
            severity failure;

        -- Class 1: larger logit 20 must replace class 0.
        fc_b_data_i <= to_signed(20, ACC_WIDTH);
        load_bias_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        load_bias_i <= '0';
        class_idx_i <= to_unsigned(1, class_idx_i'length);
        argmax_en_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        argmax_en_i <= '0';

        assert argmax_best_class_o = "0001" and
               argmax_max_logit_o = to_signed(20, LOGIT_WIDTH)
            report "FAIL: Argmax did not update to larger class-1 logit"
            severity failure;

        -- Class 2: equal logit must preserve class 1.
        fc_b_data_i <= to_signed(20, ACC_WIDTH);
        load_bias_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        load_bias_i <= '0';
        class_idx_i <= to_unsigned(2, class_idx_i'length);
        argmax_en_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        argmax_en_i <= '0';

        assert argmax_best_class_o = "0001" and
               argmax_max_logit_o = to_signed(20, LOGIT_WIDTH)
            report "FAIL: Argmax tie-breaking did not preserve lower class"
            severity failure;

        -- Class 3: smaller logit must not replace class 1.
        fc_b_data_i <= to_signed(15, ACC_WIDTH);
        load_bias_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        load_bias_i <= '0';
        class_idx_i <= to_unsigned(3, class_idx_i'length);
        argmax_en_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        argmax_en_i <= '0';

        assert argmax_best_class_o = "0001" and
               argmax_max_logit_o = to_signed(20, LOGIT_WIDTH)
            report "FAIL: smaller logit incorrectly changed Argmax winner"
            severity failure;

        report "PASS: Argmax integration and tie-breaking" severity note;

        ----------------------------------------------------------------------
        -- TEST 8: OUTPUT LATCH AND SEVEN-SEGMENT DECODER
        ----------------------------------------------------------------------
        out_latch_en_i <= '1';
        wait until rising_edge(clk); wait for 1 ns;
        out_latch_en_i <= '0';

        assert display_class_o = "0001"
            report "FAIL: output latch did not capture best class 1"
            severity failure;

        assert hex0_o = "1111001"
            report "FAIL: HEX0 pattern for digit 1 is incorrect"
            severity failure;

        report "PASS: output latch and active-low HEX0 decoder" severity note;

        ----------------------------------------------------------------------
        -- COMPLETE
        ----------------------------------------------------------------------
        tb_done <= '1';
        wait for 1 ns;
        report "==================================================" severity note;
        report "ALL CNN DATAPATH INTEGRATION TESTS PASSED" severity note;
        report "TB DONE at " & time'image(now) severity note;
        report "==================================================" severity note;

        wait;
    end process;

end architecture sim;
