-- ============================================================================
-- Testbench : tb_fc_memory_integration
-- Project   : CNN Accelerator - EL2102 Digital Systems
-- Purpose   : Stage 5.3 integration test for the actual MegaWizard memories
--             and the existing single-PE FC datapath.
--
-- Integrated blocks:
--   * pool_ram.vhd       -> pool_ram_ip (MegaWizard single-port RAM)
--   * fc_weight_rom.vhd -> fc_weight_rom_ip (MegaWizard ROM)
--   * fc_bias_rom.vhd   -> fc_bias_rom_ip (MegaWizard ROM)
--   * fc_engine.vhd     -> existing mac_pe as PE0
--
-- Test method:
--   1. Write 676 deterministic feature values into POOL_RAM:
--        X(i) = (37*i + 11) mod 256
--   2. For each class 0..9:
--        - Read that class bias from FC_BIAS_ROM.
--        - Load the bias into the FC accumulator.
--        - Read feature i from POOL_RAM and weight (class*676+i)
--          from FC_WEIGHT_ROM.
--        - Apply one MAC operation to the existing FC PE0.
--   3. Compare all ten logits with values independently calculated from
--      the uploaded FC MIF files.
--
-- Run Questa/ModelSim from the project root so MegaWizard init_file paths
--   ./MEM_INIT/fc_weight_rom.mif and ./MEM_INIT/fc_bias_rom.mif resolve.
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity tb_fc_memory_integration is
end entity tb_fc_memory_integration;

architecture sim of tb_fc_memory_integration is

    constant CLK_PERIOD : time := 20 ns;

    type integer_array_t is array (natural range <>) of integer;

    constant EXPECTED_BIASES : integer_array_t(0 to FC_CLASSES-1) := (
        -50, 1278, 241, -926, -259, 1276, -318, 1115, -1919, -625
    );

    constant EXPECTED_LOGITS : integer_array_t(0 to FC_CLASSES-1) := (
        -416224, -323363, -13330, -95450, -495407,
        122293, -358672, -192896, -418518, -541963
    );

    signal clk      : std_logic := '0';
    signal sim_done : std_logic := '0';
    signal rst_n    : std_logic := '0';

    -- POOL_RAM interface
    signal pool_we       : std_logic := '0';
    signal pool_re       : std_logic := '0';
    signal pool_addr     : pool_addr_t := (others => '0');
    signal pool_wr_data  : pool_t := (others => '0');
    signal pool_rd_data  : pool_t;
    signal pool_rd_valid : std_logic;

    -- FC_WEIGHT_ROM interface
    signal fc_w_re    : std_logic := '0';
    signal fc_w_addr  : fc_weight_addr_t := (others => '0');
    signal fc_w_data  : weight_t;
    signal fc_w_valid : std_logic;

    -- FC_BIAS_ROM interface
    signal fc_b_re    : std_logic := '0';
    signal fc_b_addr  : fc_bias_addr_t := (others => '0');
    signal fc_b_data  : bias_t;
    signal fc_b_valid : std_logic;

    -- FC engine interface
    signal clr_acc_i   : std_logic := '0';
    signal load_bias_i : std_logic := '0';
    signal mac_en_i    : std_logic := '0';
    signal feature_i   : pixel_t := (others => '0');
    signal weight_i    : weight_t := (others => '0');
    signal bias_i      : bias_t := (others => '0');
    signal logit_o     : logit_t;

begin

    ------------------------------------------------------------------------
    -- 50 MHz clock. Stops after sim_done is asserted.
    ------------------------------------------------------------------------
    clock_gen : process
    begin
        while sim_done = '0' loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    ------------------------------------------------------------------------
    -- Actual memory wrappers from RTL/memory.
    ------------------------------------------------------------------------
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

    ------------------------------------------------------------------------
    -- Existing FC arithmetic datapath: one MAC PE (PE0).
    ------------------------------------------------------------------------
    U_FC_ENGINE : entity work.fc_engine
        port map (
            clk          => clk,
            rst_n        => rst_n,
            clr_acc_i    => clr_acc_i,
            load_bias_i  => load_bias_i,
            mac_en_i     => mac_en_i,
            feature_i    => feature_i,
            weight_i     => weight_i,
            bias_i       => bias_i,
            logit_o      => logit_o
        );

    ------------------------------------------------------------------------
    -- Test sequence
    ------------------------------------------------------------------------
    stimulus : process
        variable bias_v             : bias_t;
        variable expected_feature   : integer;
        variable weight_address     : integer;
        variable observed_logit     : integer;
        variable feature_buffer     : pool_t;
        variable weight_buffer      : weight_t;
    begin
        report "============================================================";
        report "TB START: FC memory + PE0 integration test";
        report "============================================================";

        -- Initial synchronous reset of the MAC PE.
        rst_n <= '0';
        wait until rising_edge(clk);
        wait until rising_edge(clk);
        wait for 1 ns;
        assert logit_o = to_signed(0, LOGIT_WIDTH)
            report "FAIL: accumulator was not reset to zero"
            severity failure;
        report "PASS: FC PE reset";

        wait until falling_edge(clk);
        rst_n <= '1';

        --------------------------------------------------------------------
        -- Step 1: preload all 676 features into the actual POOL_RAM IP.
        --------------------------------------------------------------------
        report "INFO: preloading 676 features into POOL_RAM";

        for i in 0 to FC_INPUTS-1 loop
            wait until falling_edge(clk);
            pool_we      <= '1';
            pool_re      <= '0';
            pool_addr    <= to_unsigned(i, POOL_ADDR_WIDTH);
            pool_wr_data <= to_unsigned((37*i + 11) mod 256, POOL_DATA_WIDTH);

            wait until rising_edge(clk);
            wait for 1 ns;
        end loop;

        wait until falling_edge(clk);
        pool_we <= '0';
        pool_re <= '0';
        report "PASS: 676 feature values written to POOL_RAM";

        --------------------------------------------------------------------
        -- Step 2: calculate all ten classes using actual FC ROM contents.
        --------------------------------------------------------------------
        for cls in 0 to FC_CLASSES-1 loop

            report "INFO: starting FC class " & integer'image(cls);

            --------------------------------------------------------------
            -- Read one signed int32 bias from FC_BIAS_ROM.
            --------------------------------------------------------------
            wait until falling_edge(clk);
            fc_b_re   <= '1';
            fc_b_addr <= to_unsigned(cls, FC_B_ADDR_WIDTH);

            wait until rising_edge(clk);
            wait for 1 ns;

            assert fc_b_valid = '1'
                report "FAIL: FC bias ROM valid was not asserted for class " & integer'image(cls)
                severity failure;

            bias_v := fc_b_data;
            assert to_integer(bias_v) = EXPECTED_BIASES(cls)
                report "FAIL: FC bias mismatch at class " & integer'image(cls)
                severity failure;

            wait until falling_edge(clk);
            fc_b_re      <= '0';
            bias_i       <= bias_v;
            load_bias_i  <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;
            load_bias_i <= '0';

            --------------------------------------------------------------
            -- Prefetch feature 0 and weight (class*676 + 0).
            -- The RAM/ROM wrappers have one-cycle synchronous address
            -- registration and an unregistered data output.
            --------------------------------------------------------------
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
                report "FAIL: FC weight prefetch valid missing for class " & integer'image(cls)
                severity failure;

            feature_buffer := pool_rd_data;
            weight_buffer  := fc_w_data;

            expected_feature := (37*0 + 11) mod 256;
            assert to_integer(feature_buffer) = expected_feature
                report "FAIL: POOL_RAM data mismatch at feature 0"
                severity failure;

            --------------------------------------------------------------
            -- Pipelined loop: one MAC per clock after the initial prefetch.
            -- While PE0 consumes feature i / weight i at a rising edge,
            -- the memories are requested for feature i+1 / weight i+1.
            --------------------------------------------------------------
            for i in 0 to FC_INPUTS-1 loop
                wait until falling_edge(clk);

                -- Present the buffered operands for the next MAC edge.
                feature_i <= feature_buffer;
                weight_i  <= weight_buffer;
                mac_en_i  <= '1';

                if i < FC_INPUTS-1 then
                    -- Issue the next memory read in parallel with this MAC.
                    pool_re   <= '1';
                    pool_addr <= to_unsigned(i+1, POOL_ADDR_WIDTH);

                    weight_address := cls * FC_INPUTS + i + 1;
                    fc_w_re   <= '1';
                    fc_w_addr <= to_unsigned(weight_address, FC_W_ADDR_WIDTH);
                else
                    -- No further read is needed after feature 675.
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
                        report "FAIL: FC weight read-valid missing at address " & integer'image(cls * FC_INPUTS + i + 1)
                        severity failure;

                    feature_buffer := pool_rd_data;
                    weight_buffer  := fc_w_data;

                    expected_feature := (37*(i+1) + 11) mod 256;
                    assert to_integer(feature_buffer) = expected_feature
                        report "FAIL: POOL_RAM data mismatch at feature " & integer'image(i+1)
                        severity failure;
                end if;
            end loop;

            --------------------------------------------------------------
            -- Compare the completed class logit against Python reference.
            --------------------------------------------------------------
            observed_logit := to_integer(logit_o);
            assert observed_logit = EXPECTED_LOGITS(cls)
                report "FAIL: logit mismatch at class " & integer'image(cls) &
                       ". Expected " & integer'image(EXPECTED_LOGITS(cls)) &
                       ", got " & integer'image(observed_logit)
                severity failure;

            report "PASS: class " & integer'image(cls) &
                   " logit = " & integer'image(observed_logit);
        end loop;

        report "============================================================";
        report "ALL 10 FC MEMORY-INTEGRATION TESTS PASSED";
        report "============================================================";

        sim_done <= '1';
        wait;
    end process;

end architecture sim;
