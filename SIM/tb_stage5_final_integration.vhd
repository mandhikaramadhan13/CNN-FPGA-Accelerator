-- ============================================================================
-- Testbench : tb_stage5_final_integration
-- Project   : CNN Accelerator - EL2102 Sistem Digital
-- Stage     : 5 - FC Engine, Argmax, Seven Segment Decoder
--
-- PURPOSE
--   End-to-end verification of the Stage 5 datapath using the ACTUAL memory
--   wrappers and MegaWizard IP used by the project:
--     * pool_ram.vhd       -> pool_ram_ip (676 x 8, synchronous address)
--     * fc_weight_rom.vhd -> fc_weight_rom_ip (6760 x 8, synchronous address)
--     * fc_bias_rom.vhd   -> fc_bias_rom_ip (10 x 32, synchronous address)
--     * conv_pe_array.vhd -> four physical mac_pe units; PE0 is reused for FC
--     * argmax.vhd        -> signed maximum, strict greater-than tie rule
--     * sevenseg_decoder  -> active-low DE1 HEX0 pattern
--
-- TEST FLOW
--   1. Reset the shared four-PE bank and Argmax.
--   2. Pulse Argmax initialization once (start-of-inference behavior).
--   3. Write 676 deterministic uint8 features into the actual POOL_RAM IP:
--          X(i) = (37*i + 11) mod 256
--   4. Keep fc_mode_i='1' so only physical PE0 is active for FC. For classes
--      0..9 in ascending order:
--        a. Read the class bias from the actual FC_BIAS_ROM.
--        b. Load the bias into PE0.
--        c. Prefetch feature 0 and weight (class*676 + 0).
--        d. Execute 676 MACs. Each MAC consumes the current buffered pair while
--           the memories fetch the NEXT pair on the same rising clock edge.
--           This models the one-cycle registered-address / unregistered-data
--           memory timing configured in the supplied MegaWizard IPs.
--        e. Compare the completed logit in Argmax on the following clock edge.
--   5. Verify all 10 logits, the running Argmax result, and final HEX0 digit 5.
--
-- IMPORTANT SCOPE
--   This testbench is a Stage 5 DATAPATH integration test. Its stimulus process
--   plays the role of the future controller for sequencing class/feature reads.
--   It does NOT verify the 11-state cnn_controller or top-level control flow;
--   those belong to Stage 6 as agreed in the project roadmap.
--
-- Run from the project root so MegaWizard init_file paths resolve:
--   ./MEM_INIT/fc_weight_rom.mif
--   ./MEM_INIT/fc_bias_rom.mif
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity tb_stage5_final_integration is
end entity tb_stage5_final_integration;

architecture sim of tb_stage5_final_integration is

    constant CLK_PERIOD : time := 20 ns; -- 50 MHz, same clock as Milestone 2

    type integer_array_t is array (natural range <>) of integer;
    type digit_array_t   is array (natural range <>) of natural range 0 to 9;

    constant EXPECTED_BIASES : integer_array_t(0 to FC_CLASSES-1) := (
        -50, 1278, 241, -926, -259, 1276, -318, 1115, -1919, -625
    );

    constant EXPECTED_LOGITS : integer_array_t(0 to FC_CLASSES-1) := (
        -416224, -323363, -13330, -95450, -495407,
        122293, -358672, -192896, -418518, -541963
    );

    -- Expected winner after each class has been evaluated in ascending order.
    constant EXPECTED_BEST_CLASS : digit_array_t(0 to FC_CLASSES-1) := (
        0, 1, 2, 2, 2, 5, 5, 5, 5, 5
    );

    constant EXPECTED_MAX_LOGIT : integer_array_t(0 to FC_CLASSES-1) := (
        -416224, -323363, -13330, -13330, -13330,
        122293, 122293, 122293, 122293, 122293
    );

    subtype seg_pattern_t is std_logic_vector(6 downto 0);
    constant EXPECTED_HEX5 : seg_pattern_t := "0010010"; -- DE1 active-low digit 5
    constant LOGIT_MIN_VALUE : logit_t := x"80000000";

    signal clk      : std_logic := '0';
    signal rst_n    : std_logic := '0';
    signal sim_done : std_logic := '0';
    signal tb_done  : std_logic := '0';

    -- Progress visibility for the waveform.
    signal phase_trace   : natural range 0 to 5 := 0;
    signal class_trace   : natural range 0 to FC_CLASSES := 0;
    signal feature_trace : natural range 0 to FC_INPUTS := 0;

    -- Actual POOL_RAM wrapper interface.
    signal pool_we       : std_logic := '0';
    signal pool_re       : std_logic := '0';
    signal pool_addr     : pool_addr_t := (others => '0');
    signal pool_wr_data  : pool_t := (others => '0');
    signal pool_rd_data  : pool_t;
    signal pool_rd_valid : std_logic;

    -- Actual FC_WEIGHT_ROM wrapper interface.
    signal fc_w_re       : std_logic := '0';
    signal fc_w_addr     : fc_weight_addr_t := (others => '0');
    signal fc_w_data     : weight_t;
    signal fc_w_valid    : std_logic;

    -- Actual FC_BIAS_ROM wrapper interface.
    signal fc_b_re       : std_logic := '0';
    signal fc_b_addr     : fc_bias_addr_t := (others => '0');
    signal fc_b_data     : bias_t;
    signal fc_b_valid    : std_logic;

    -- Shared four-PE bank interface. FC mode routes the FC operands to
    -- physical PE0 and disables PE1..PE3. This is the actual shared-PE
    -- architecture required by Milestone 2 (no fifth MAC PE is instantiated).
    signal clr_acc_i       : std_logic := '0';
    signal load_bias_i     : std_logic := '0';
    signal mac_en_i        : std_logic := '0';
    signal fc_mode_i       : std_logic := '1';
    signal conv_pixel_i    : pixel_t := (others => '0');
    signal conv_weight_i   : std_logic_vector(31 downto 0) := (others => '0');
    signal conv_bias_array : acc_array_t(0 to CONV_FILTERS-1) := (others => (others => '0'));
    signal feature_i       : pixel_t := (others => '0');
    signal weight_i        : weight_t := (others => '0');
    signal bias_i          : bias_t := (others => '0');
    signal pe_acc_array    : acc_array_t(0 to CONV_FILTERS-1);
    signal logit_o         : logit_t;

    -- Argmax and final HEX0 interface.
    signal argmax_init_i   : std_logic := '0';
    signal argmax_en_i     : std_logic := '0';
    signal class_idx_i     : fc_bias_addr_t := (others => '0');
    signal best_class_o    : std_logic_vector(3 downto 0);
    signal max_logit_o     : logit_t;
    signal hex0_o          : std_logic_vector(6 downto 0);

    function expected_feature(index_value : natural) return natural is
    begin
        return (37 * integer(index_value) + 11) mod 256;
    end function;

    function expected_hex(digit_value : natural) return seg_pattern_t is
    begin
        case digit_value is
            when 0      => return "1000000";
            when 1      => return "1111001";
            when 2      => return "0100100";
            when 3      => return "0110000";
            when 4      => return "0011001";
            when 5      => return "0010010";
            when 6      => return "0000010";
            when 7      => return "1111000";
            when 8      => return "0000000";
            when 9      => return "0010000";
            when others => return "1111111";
        end case;
    end function;

begin

    --------------------------------------------------------------------------
    -- 50 MHz clock. It stops naturally after sim_done is asserted.
    --------------------------------------------------------------------------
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
    end process clock_gen;

    --------------------------------------------------------------------------
    -- Actual memory wrappers / MegaWizard IPs.
    --------------------------------------------------------------------------
    U_POOL_RAM : entity work.pool_ram
        port map (
            clk           => clk,
            pool_we       => pool_we,
            pool_re       => pool_re,
            pool_addr     => pool_addr,
            pool_wr_data  => pool_wr_data,
            pool_rd_data  => pool_rd_data,
            pool_rd_valid => pool_rd_valid
        );

    U_FC_WEIGHT_ROM : entity work.fc_weight_rom
        port map (
            clk          => clk,
            fc_w_re      => fc_w_re,
            fc_w_addr    => fc_w_addr,
            fc_w_data    => fc_w_data,
            fc_w_valid   => fc_w_valid
        );

    U_FC_BIAS_ROM : entity work.fc_bias_rom
        port map (
            clk          => clk,
            fc_b_re      => fc_b_re,
            fc_b_addr    => fc_b_addr,
            fc_b_data    => fc_b_data,
            fc_b_valid   => fc_b_valid
        );

    --------------------------------------------------------------------------
    -- Existing arithmetic / classification / display modules.
    --------------------------------------------------------------------------
    U_SHARED_PE_ARRAY : entity work.conv_pe_array
        port map (
            clk             => clk,
            rst_n           => rst_n,
            clr_acc_i       => clr_acc_i,
            load_bias_i     => load_bias_i,
            mac_en_i        => mac_en_i,
            pixel_i         => conv_pixel_i,
            packed_weight_i => conv_weight_i,
            bias_array_i    => conv_bias_array,
            fc_mode_i       => fc_mode_i,
            fc_feature_i    => feature_i,
            fc_weight_i     => weight_i,
            fc_bias_i       => bias_i,
            acc_array_o     => pe_acc_array
        );

    -- During FC mode the FC accumulator is the physical PE0 accumulator.
    logit_o <= pe_acc_array(0);

    U_ARGMAX : entity work.argmax
        port map (
            clk             => clk,
            rst_n           => rst_n,
            argmax_init_i   => argmax_init_i,
            argmax_en_i     => argmax_en_i,
            current_logit_i => logit_o,
            class_idx_i     => class_idx_i,
            best_class_o    => best_class_o,
            max_logit_o     => max_logit_o
        );

    U_SEVENSEG : entity work.sevenseg_decoder
        port map (
            best_class_i => best_class_o,
            hex0_o       => hex0_o
        );

    --------------------------------------------------------------------------
    -- Main Stage 5 sequence. This process emulates the controller's expected
    -- memory/control schedule without instantiating the Stage 6 FSM.
    --------------------------------------------------------------------------
    stimulus : process
        variable bias_v             : bias_t;
        variable feature_buffer    : pool_t;
        variable weight_buffer     : weight_t;
        variable expected_max_v    : integer := integer'low;
        variable expected_class_v  : natural range 0 to 9 := 0;
        variable observed_logit_v  : integer;
        variable weight_address_v  : natural;
        variable expected_feat_v   : natural;
    begin
        report "============================================================" severity note;
        report "TB START: FINAL STAGE 5 DATAPATH INTEGRATION" severity note;
        report "Actual MegaWizard POOL_RAM + FC ROM + FC PE0 + Argmax + HEX0" severity note;
        report "============================================================" severity note;

        ----------------------------------------------------------------------
        -- Phase 0: reset.
        ----------------------------------------------------------------------
        phase_trace <= 0;
        rst_n <= '0';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;

        assert logit_o = to_signed(0, LOGIT_WIDTH)
            report "FAIL: shared PE0 accumulator did not reset to zero"
            severity failure;
        assert pe_acc_array(1) = to_signed(0, ACC_WIDTH) and
               pe_acc_array(2) = to_signed(0, ACC_WIDTH) and
               pe_acc_array(3) = to_signed(0, ACC_WIDTH)
            report "FAIL: PE1..PE3 did not reset to zero"
            severity failure;
        assert max_logit_o = LOGIT_MIN_VALUE
            report "FAIL: Argmax reset did not initialize max_logit to INT32_MIN"
            severity failure;
        assert best_class_o = "0000"
            report "FAIL: Argmax reset did not initialize best_class to zero"
            severity failure;
        report "PASS: shared four-PE bank and Argmax reset" severity note;

        ----------------------------------------------------------------------
        -- Pulse Argmax initialization once at start of inference.
        ----------------------------------------------------------------------
        wait until falling_edge(clk);
        rst_n         <= '1';
        argmax_init_i <= '1';

        wait until rising_edge(clk);
        wait for 1 ns;
        assert max_logit_o = LOGIT_MIN_VALUE
            report "FAIL: argmax_init_i did not set max_logit to INT32_MIN"
            severity failure;
        assert best_class_o = "0000"
            report "FAIL: argmax_init_i did not set best_class to class 0"
            severity failure;
        report "PASS: Argmax one-cycle initialization" severity note;

        wait until falling_edge(clk);
        argmax_init_i <= '0';

        ----------------------------------------------------------------------
        -- Phase 1: write deterministic feature vector to actual POOL_RAM IP.
        ----------------------------------------------------------------------
        phase_trace <= 1;
        report "INFO: writing 676 deterministic features to POOL_RAM" severity note;

        for i in 0 to FC_INPUTS-1 loop
            wait until falling_edge(clk);
            pool_we      <= '1';
            pool_re      <= '0';
            pool_addr    <= to_unsigned(i, POOL_ADDR_WIDTH);
            pool_wr_data <= to_unsigned(expected_feature(i), POOL_DATA_WIDTH);

            wait until rising_edge(clk);
            wait for 1 ns;
        end loop;

        wait until falling_edge(clk);
        pool_we <= '0';
        pool_re <= '0';
        report "PASS: all 676 features written to actual POOL_RAM" severity note;

        ----------------------------------------------------------------------
        -- Phase 2: calculate all ten classes using the actual FC ROMs.
        ----------------------------------------------------------------------
        phase_trace <= 2;

        for cls in 0 to FC_CLASSES-1 loop
            class_trace <= cls;
            report "INFO: processing FC class " & integer'image(cls) severity note;

            ------------------------------------------------------------------
            -- 2a. Read bias for this class from actual FC_BIAS_ROM.
            ------------------------------------------------------------------
            wait until falling_edge(clk);
            fc_b_re   <= '1';
            fc_b_addr <= to_unsigned(cls, FC_B_ADDR_WIDTH);

            wait until rising_edge(clk);
            wait for 1 ns;

            assert fc_b_valid = '1'
                report "FAIL: FC_BIAS_ROM valid missing for class " & integer'image(cls)
                severity failure;

            bias_v := fc_b_data;
            assert to_integer(bias_v) = EXPECTED_BIASES(cls)
                report "FAIL: FC_BIAS_ROM data mismatch for class " & integer'image(cls)
                severity failure;

            wait until falling_edge(clk);
            fc_b_re     <= '0';
            bias_i      <= bias_v;
            load_bias_i <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;
            load_bias_i <= '0';

            assert to_integer(logit_o) = EXPECTED_BIASES(cls)
                report "FAIL: PE0 did not load the expected bias for class " & integer'image(cls)
                severity failure;

            ------------------------------------------------------------------
            -- 2b. Prefetch feature 0 and weight (class*676 + 0).
            ------------------------------------------------------------------
            wait until falling_edge(clk);
            pool_re   <= '1';
            pool_we   <= '0';
            pool_addr <= to_unsigned(0, POOL_ADDR_WIDTH);

            fc_w_re   <= '1';
            fc_w_addr <= to_unsigned(cls * FC_INPUTS, FC_W_ADDR_WIDTH);

            wait until rising_edge(clk);
            wait for 1 ns;

            assert pool_rd_valid = '1'
                report "FAIL: POOL_RAM prefetch valid missing for class " & integer'image(cls)
                severity failure;
            assert fc_w_valid = '1'
                report "FAIL: FC_WEIGHT_ROM prefetch valid missing for class " & integer'image(cls)
                severity failure;

            feature_buffer := pool_rd_data;
            weight_buffer  := fc_w_data;

            expected_feat_v := expected_feature(0);
            assert to_integer(feature_buffer) = expected_feat_v
                report "FAIL: POOL_RAM feature 0 mismatch"
                severity failure;

            ------------------------------------------------------------------
            -- 2c. 676 MACs. During each MAC edge the memories fetch the next
            --     operands. This matches the supplied registered-address,
            --     unregistered-output MegaWizard memory configuration.
            ------------------------------------------------------------------
            for i in 0 to FC_INPUTS-1 loop
                feature_trace <= i;

                wait until falling_edge(clk);
                feature_i <= feature_buffer;
                weight_i  <= weight_buffer;
                mac_en_i  <= '1';

                if i < FC_INPUTS-1 then
                    pool_re   <= '1';
                    pool_addr <= to_unsigned(i+1, POOL_ADDR_WIDTH);

                    weight_address_v := cls * FC_INPUTS + i + 1;
                    fc_w_re   <= '1';
                    fc_w_addr <= to_unsigned(weight_address_v, FC_W_ADDR_WIDTH);
                else
                    pool_re <= '0';
                    fc_w_re <= '0';
                end if;

                wait until rising_edge(clk);
                wait for 1 ns;
                mac_en_i <= '0';

                if i < FC_INPUTS-1 then
                    assert pool_rd_valid = '1'
                        report "FAIL: POOL_RAM read-valid missing at feature " & integer'image(i+1)
                        severity failure;
                    assert fc_w_valid = '1'
                        report "FAIL: FC_WEIGHT_ROM read-valid missing at weight address " &
                               integer'image(cls * FC_INPUTS + i + 1)
                        severity failure;

                    feature_buffer := pool_rd_data;
                    weight_buffer  := fc_w_data;

                    expected_feat_v := expected_feature(i+1);
                    assert to_integer(feature_buffer) = expected_feat_v
                        report "FAIL: POOL_RAM data mismatch at feature " & integer'image(i+1)
                        severity failure;
                end if;
            end loop;

            ------------------------------------------------------------------
            -- 2d. Verify this class logit against the MIF-derived reference.
            ------------------------------------------------------------------
            observed_logit_v := to_integer(logit_o);
            assert observed_logit_v = EXPECTED_LOGITS(cls)
                report "FAIL: FC logit mismatch at class " & integer'image(cls) &
                       ". Expected " & integer'image(EXPECTED_LOGITS(cls)) &
                       ", observed " & integer'image(observed_logit_v)
                severity failure;

            assert pe_acc_array(1) = to_signed(0, ACC_WIDTH) and
                   pe_acc_array(2) = to_signed(0, ACC_WIDTH) and
                   pe_acc_array(3) = to_signed(0, ACC_WIDTH)
                report "FAIL: PE1..PE3 changed during FC shared-PE mode"
                severity failure;

            report "PASS: FC class " & integer'image(cls) &
                   " logit = " & integer'image(observed_logit_v)
                severity note;

            ------------------------------------------------------------------
            -- 2e. Compare this completed logit in Argmax on the NEXT rising
            --     edge. Argmax therefore samples the stable, final PE0 logit.
            ------------------------------------------------------------------
            wait until falling_edge(clk);
            class_idx_i <= to_unsigned(cls, FC_B_ADDR_WIDTH);
            argmax_en_i <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;
            argmax_en_i <= '0';

            if EXPECTED_LOGITS(cls) > expected_max_v then
                expected_max_v   := EXPECTED_LOGITS(cls);
                expected_class_v := cls;
            end if;

            assert to_integer(max_logit_o) = EXPECTED_MAX_LOGIT(cls)
                report "FAIL: Argmax max_logit mismatch after class " & integer'image(cls)
                severity failure;

            assert to_integer(unsigned(best_class_o)) = EXPECTED_BEST_CLASS(cls)
                report "FAIL: Argmax best_class mismatch after class " & integer'image(cls)
                severity failure;

            assert to_integer(max_logit_o) = expected_max_v
                report "FAIL: Argmax running maximum mismatch"
                severity failure;

            assert to_integer(unsigned(best_class_o)) = expected_class_v
                report "FAIL: Argmax running class mismatch"
                severity failure;

            assert hex0_o = expected_hex(expected_class_v)
                report "FAIL: HEX0 pattern mismatch after class " & integer'image(cls)
                severity failure;

            report "PASS: Argmax after class " & integer'image(cls) &
                   " -> digit " & integer'image(expected_class_v) &
                   ", max_logit = " & integer'image(expected_max_v)
                severity note;
        end loop;

        ----------------------------------------------------------------------
        -- Final end-to-end output assertions.
        ----------------------------------------------------------------------
        phase_trace <= 5;
        class_trace <= FC_CLASSES;
        feature_trace <= FC_INPUTS;

        assert to_integer(unsigned(best_class_o)) = 5
            report "FAIL: final predicted class must be 5 for this test vector"
            severity failure;

        assert to_integer(max_logit_o) = 122293
            report "FAIL: final max_logit must be 122293"
            severity failure;

        assert hex0_o = EXPECTED_HEX5
            report "FAIL: DE1 HEX0 did not display digit 5 (active-low pattern)"
            severity failure;

        report "PASS: final Argmax winner = class 5, logit = 122293" severity note;
        report "PASS: final DE1 HEX0 pattern = 0010010 (digit 5)" severity note;
        report "============================================================" severity note;
        report "ALL STAGE 5 DATAPATH INTEGRATION TESTS PASSED" severity note;
        report "============================================================" severity note;

        -- Stop the clock cleanly. With all processes waiting, 'run -all'
        -- returns naturally (no permanent free-running clock / no breakpoint).
        tb_done  <= '1';
        sim_done <= '1';
        wait;
    end process stimulus;

    --------------------------------------------------------------------------
    -- Watchdog: prevents an accidental infinite simulation if the test flow
    -- fails to reach its completion signal within 200 us.
    --------------------------------------------------------------------------
    watchdog : process
    begin
        wait until tb_done = '1' for 200 us;
        assert tb_done = '1'
            report "FAIL: Stage 5 integration test timed out after 200 us"
            severity failure;
        wait;
    end process watchdog;

end architecture sim;
