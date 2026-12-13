-- ============================================================================
-- Testbench : tb_cnn_controller
-- Stage     : 6.3 - CNN Controller Verification
-- Target    : ModelSim-Altera 10.1d / Quartus II 13.0sp1
--
-- Checks:
--   1. Image load handshake
--   2. CONV bias loading
--   3. Convolution image/weight addresses
--   4. FMAP write/read addresses
--   5. Pooling valid and first-sample control
--   6. POOL and FC weight addresses
--   7. CONV and FC MAC counts
--   8. Argmax sequencing
--   9. Controller DONE and return to IDLE
--
-- IMPORTANT:
--   Clock stops automatically after PASS or watchdog timeout.
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity tb_cnn_controller is
end entity tb_cnn_controller;

architecture sim of tb_cnn_controller is

    constant CLK_PERIOD : time := 20 ns;

    signal clk      : std_logic := '0';
    signal sim_done : std_logic := '0';

    signal rst_n            : std_logic := '0';
    signal start_i          : std_logic := '0';
    signal img_load_start_i : std_logic := '0';
    signal img_load_done_i  : std_logic := '0';

    -- Memory valid signals
    signal img_rd_valid_i  : std_logic := '0';
    signal conv_w_valid_i  : std_logic := '0';
    signal conv_b_valid_i  : std_logic := '0';
    signal fmap_rd_valid_i : std_logic := '0';
    signal pool_rd_valid_i : std_logic := '0';
    signal fc_w_valid_i    : std_logic := '0';
    signal fc_b_valid_i    : std_logic := '0';

    -- Controller status
    signal ready_o : std_logic;
    signal busy_o  : std_logic;
    signal done_o  : std_logic;

    -- IMG interface
    signal img_addr_o : img_addr_t;
    signal img_re_o   : std_logic;

    -- CONV weight interface
    signal conv_w_addr_o : conv_weight_addr_t;
    signal conv_w_re_o   : std_logic;

    -- CONV bias interface
    signal conv_b_addr_o : conv_bias_addr_t;
    signal conv_b_re_o   : std_logic;

    -- FMAP interface
    signal fmap_addr_o : fmap_addr_t;
    signal fmap_we_o   : std_logic;
    signal fmap_re_o   : std_logic;

    -- POOL interface
    signal pool_addr_o : pool_addr_t;
    signal pool_we_o   : std_logic;
    signal pool_re_o   : std_logic;

    -- FC weight interface
    signal fc_w_addr_o : fc_weight_addr_t;
    signal fc_w_re_o   : std_logic;

    -- FC bias interface
    signal fc_b_addr_o : fc_bias_addr_t;
    signal fc_b_re_o   : std_logic;

    -- Datapath control
    signal bias_load_en_o : std_logic;
    signal bias_idx_o     : conv_bias_addr_t;

    signal clr_acc_o      : std_logic;
    signal argmax_init_o  : std_logic;
    signal load_bias_o    : std_logic;
    signal mac_en_o       : std_logic;
    signal fc_mode_o      : std_logic;

    signal ch_sel_o       : unsigned(1 downto 0);
    signal relu_en_o      : std_logic;
    signal pool_en_o      : std_logic;
    signal pool_first_o   : std_logic;
    signal requant_en_o   : std_logic;

    signal argmax_en_o    : std_logic;
    signal class_idx_o    : fc_bias_addr_t;
    signal out_latch_en_o : std_logic;

    -- Scoreboard counters
    signal sb_conv_bias_reads : integer := 0;
    signal sb_conv_mac_count  : integer := 0;
    signal sb_fc_mac_count    : integer := 0;

    signal sb_fmap_writes : integer := 0;
    signal sb_fmap_reads  : integer := 0;

    signal sb_pool_writes : integer := 0;
    signal sb_pool_reads  : integer := 0;

    signal sb_fc_weight_reads : integer := 0;
    signal sb_fc_bias_reads   : integer := 0;

    signal sb_mac_count       : integer := 0;
    signal sb_argmax_count    : integer := 0;
    signal sb_done_count      : integer := 0;
    signal sb_out_latch_count : integer := 0;

    signal sb_conv_bias_loads     : integer := 0;
    signal sb_conv_bias_acc_loads : integer := 0;
    signal sb_fc_bias_acc_loads   : integer := 0;
    signal sb_pool_valid_count    : integer := 0;

begin

    --------------------------------------------------------------------------
    -- FINITE CLOCK GENERATOR
    --
    -- Unlike the old continuous clock assignment, this clock stops when
    -- sim_done becomes '1'.
    --
    -- This allows ModelSim command "run -all" to terminate naturally.
    --------------------------------------------------------------------------

    clock_gen : process
    begin

        while sim_done = '0' loop

            clk <= '0';
            wait for CLK_PERIOD / 2;

            exit when sim_done = '1';

            clk <= '1';
            wait for CLK_PERIOD / 2;

        end loop;

        wait;

    end process clock_gen;


    --------------------------------------------------------------------------
    -- DEVICE UNDER TEST
    --------------------------------------------------------------------------

    DUT : entity work.cnn_controller

        port map (

            clk => clk,
            rst_n => rst_n,

            start_i => start_i,
            img_load_start_i => img_load_start_i,
            img_load_done_i => img_load_done_i,

            img_rd_valid_i => img_rd_valid_i,
            conv_w_valid_i => conv_w_valid_i,
            conv_b_valid_i => conv_b_valid_i,

            fmap_rd_valid_i => fmap_rd_valid_i,
            pool_rd_valid_i => pool_rd_valid_i,

            fc_w_valid_i => fc_w_valid_i,
            fc_b_valid_i => fc_b_valid_i,

            ready_o => ready_o,
            busy_o => busy_o,
            done_o => done_o,

            img_addr_o => img_addr_o,
            img_re_o => img_re_o,

            conv_w_addr_o => conv_w_addr_o,
            conv_w_re_o => conv_w_re_o,

            conv_b_addr_o => conv_b_addr_o,
            conv_b_re_o => conv_b_re_o,

            fmap_addr_o => fmap_addr_o,
            fmap_we_o => fmap_we_o,
            fmap_re_o => fmap_re_o,

            pool_addr_o => pool_addr_o,
            pool_we_o => pool_we_o,
            pool_re_o => pool_re_o,

            fc_w_addr_o => fc_w_addr_o,
            fc_w_re_o => fc_w_re_o,

            fc_b_addr_o => fc_b_addr_o,
            fc_b_re_o => fc_b_re_o,

            bias_load_en_o => bias_load_en_o,
            bias_idx_o => bias_idx_o,

            clr_acc_o => clr_acc_o,
            argmax_init_o => argmax_init_o,
            load_bias_o => load_bias_o,
            mac_en_o => mac_en_o,
            fc_mode_o => fc_mode_o,

            ch_sel_o => ch_sel_o,
            relu_en_o => relu_en_o,
            pool_en_o => pool_en_o,
            pool_first_o => pool_first_o,
            requant_en_o => requant_en_o,

            argmax_en_o => argmax_en_o,
            class_idx_o => class_idx_o,
            out_latch_en_o => out_latch_en_o

        );


    --------------------------------------------------------------------------
    -- SYNCHRONOUS MEMORY VALID MODELS
    --
    -- Each read request generates a valid response one clock later.
    --------------------------------------------------------------------------

    memory_valid_models : process(clk)
    begin

        if rising_edge(clk) then

            if rst_n = '0' then

                img_rd_valid_i <= '0';
                conv_w_valid_i <= '0';
                conv_b_valid_i <= '0';

                fmap_rd_valid_i <= '0';
                pool_rd_valid_i <= '0';

                fc_w_valid_i <= '0';
                fc_b_valid_i <= '0';

            else

                img_rd_valid_i <= img_re_o;
                conv_w_valid_i <= conv_w_re_o;
                conv_b_valid_i <= conv_b_re_o;

                fmap_rd_valid_i <= fmap_re_o;
                pool_rd_valid_i <= pool_re_o;

                fc_w_valid_i <= fc_w_re_o;
                fc_b_valid_i <= fc_b_re_o;

            end if;

        end if;

    end process memory_valid_models;


    --------------------------------------------------------------------------
    -- SCOREBOARD
    --------------------------------------------------------------------------

    scoreboard : process(clk)

        variable conv_bias_req_v : integer := 0;
        variable conv_req_v      : integer := 0;

        variable fmap_wr_v : integer := 0;
        variable fmap_rd_v : integer := 0;

        variable pool_wr_v : integer := 0;
        variable pool_rd_v : integer := 0;

        variable fc_weight_rd_v : integer := 0;
        variable fc_bias_rd_v   : integer := 0;

        variable mac_count_v : integer := 0;
        variable conv_mac_v  : integer := 0;
        variable fc_mac_v    : integer := 0;

        variable argmax_count_v : integer := 0;
        variable done_count_v   : integer := 0;
        variable out_latch_v    : integer := 0;

        variable bias_load_v     : integer := 0;
        variable conv_bias_acc_v : integer := 0;
        variable fc_bias_acc_v   : integer := 0;

        variable pool_valid_v : integer := 0;

        variable pos_i      : integer;
        variable k_i        : integer;
        variable row_i      : integer;
        variable col_i      : integer;
        variable expected_i : integer;

        variable window_i   : integer;
        variable pix_i      : integer;
        variable ch_i       : integer;
        variable pool_row_i : integer;
        variable pool_col_i : integer;

    begin

        if rising_edge(clk) then

            if rst_n = '0' then

                conv_bias_req_v := 0;
                conv_req_v := 0;

                fmap_wr_v := 0;
                fmap_rd_v := 0;

                pool_wr_v := 0;
                pool_rd_v := 0;

                fc_weight_rd_v := 0;
                fc_bias_rd_v := 0;

                mac_count_v := 0;
                conv_mac_v := 0;
                fc_mac_v := 0;

                argmax_count_v := 0;
                done_count_v := 0;
                out_latch_v := 0;

                bias_load_v := 0;
                conv_bias_acc_v := 0;
                fc_bias_acc_v := 0;

                pool_valid_v := 0;

                sb_conv_bias_reads <= 0;
                sb_conv_mac_count <= 0;
                sb_fc_mac_count <= 0;

                sb_fmap_writes <= 0;
                sb_fmap_reads <= 0;

                sb_pool_writes <= 0;
                sb_pool_reads <= 0;

                sb_fc_weight_reads <= 0;
                sb_fc_bias_reads <= 0;

                sb_mac_count <= 0;
                sb_argmax_count <= 0;
                sb_done_count <= 0;
                sb_out_latch_count <= 0;

                sb_conv_bias_loads <= 0;
                sb_conv_bias_acc_loads <= 0;
                sb_fc_bias_acc_loads <= 0;
                sb_pool_valid_count <= 0;

            else

                assert not (
                    fmap_we_o = '1' and fmap_re_o = '1'
                )
                    report "FMAP_RAM read and write asserted simultaneously"
                    severity failure;

                assert not (
                    pool_we_o = '1' and pool_re_o = '1'
                )
                    report "POOL_RAM read and write asserted simultaneously"
                    severity failure;


                if clr_acc_o = '1' then

                    assert argmax_init_o = '1'
                        report "clr_acc and argmax_init should pulse together at start"
                        severity failure;

                end if;


                --------------------------------------------------------------
                -- CONV BIAS READ
                --------------------------------------------------------------

                if conv_b_re_o = '1' then

                    assert conv_b_addr_o =
                        to_unsigned(conv_bias_req_v, conv_b_addr_o'length)

                        report "CONV bias read address/order mismatch"
                        severity failure;

                    conv_bias_req_v := conv_bias_req_v + 1;
                    sb_conv_bias_reads <= conv_bias_req_v;

                end if;


                --------------------------------------------------------------
                -- CONV BIAS REGISTER LOAD
                --------------------------------------------------------------

                if bias_load_en_o = '1' then

                    assert bias_idx_o =
                        to_unsigned(bias_load_v, bias_idx_o'length)

                        report "CONV bias destination index mismatch"
                        severity failure;

                    bias_load_v := bias_load_v + 1;
                    sb_conv_bias_loads <= bias_load_v;

                end if;


                --------------------------------------------------------------
                -- PE BIAS ACCUMULATOR LOAD
                --------------------------------------------------------------

                if load_bias_o = '1' then

                    if fc_mode_o = '1' then

                        fc_bias_acc_v := fc_bias_acc_v + 1;
                        sb_fc_bias_acc_loads <= fc_bias_acc_v;

                    else

                        conv_bias_acc_v := conv_bias_acc_v + 1;
                        sb_conv_bias_acc_loads <= conv_bias_acc_v;

                    end if;

                end if;


                --------------------------------------------------------------
                -- CONV IMAGE AND WEIGHT ADDRESS CHECK
                --------------------------------------------------------------

                if img_re_o = '1' or conv_w_re_o = '1' then

                    assert img_re_o = '1' and conv_w_re_o = '1'
                        report "CONV image and weight requests must remain aligned"
                        severity failure;

                    pos_i := conv_req_v / CONV_KERNEL_ELEMS;
                    k_i := conv_req_v mod CONV_KERNEL_ELEMS;

                    row_i := pos_i / CONV_WIDTH;
                    col_i := pos_i mod CONV_WIDTH;

                    expected_i :=
                        (row_i + (k_i / KERNEL_SIZE)) * IMG_WIDTH +
                        col_i + (k_i mod KERNEL_SIZE);

                    assert to_integer(img_addr_o) = expected_i
                        report "IMG_RAM convolution address mismatch"
                        severity failure;

                    assert to_integer(conv_w_addr_o) = k_i
                        report "CONV_WEIGHT_ROM address mismatch"
                        severity failure;

                    conv_req_v := conv_req_v + 1;

                end if;


                --------------------------------------------------------------
                -- FMAP WRITE ADDRESS CHECK
                --------------------------------------------------------------

                if fmap_we_o = '1' then

                    ch_i := fmap_wr_v mod CONV_FILTERS;
                    pos_i := fmap_wr_v / CONV_FILTERS;

                    expected_i :=
                        ch_i * CONV_POSITIONS + pos_i;

                    assert to_integer(fmap_addr_o) = expected_i
                        report "FMAP_RAM write address/order mismatch"
                        severity failure;

                    fmap_wr_v := fmap_wr_v + 1;
                    sb_fmap_writes <= fmap_wr_v;

                end if;


                --------------------------------------------------------------
                -- FMAP POOLING READ ADDRESS CHECK
                --------------------------------------------------------------

                if fmap_re_o = '1' then

                    window_i := fmap_rd_v / 4;
                    pix_i := fmap_rd_v mod 4;

                    ch_i := window_i / POOL_PER_CHANNEL;

                    expected_i := window_i mod POOL_PER_CHANNEL;

                    pool_row_i := expected_i / POOL_WIDTH;
                    pool_col_i := expected_i mod POOL_WIDTH;

                    expected_i :=
                        ch_i * CONV_POSITIONS +
                        (2 * pool_row_i + (pix_i / 2)) * CONV_WIDTH +
                        (2 * pool_col_i + (pix_i mod 2));

                    assert to_integer(fmap_addr_o) = expected_i
                        report "FMAP_RAM pooling read address mismatch"
                        severity failure;

                    fmap_rd_v := fmap_rd_v + 1;
                    sb_fmap_reads <= fmap_rd_v;

                end if;


                --------------------------------------------------------------
                -- MAXPOOL VALID CHECK
                --------------------------------------------------------------

                if pool_en_o = '1' then

                    if (pool_valid_v mod 4) = 0 then

                        assert pool_first_o = '1'
                            report "pool_first_o missing on first value of window"
                            severity failure;

                    else

                        assert pool_first_o = '0'
                            report "pool_first_o asserted after first window value"
                            severity failure;

                    end if;

                    pool_valid_v := pool_valid_v + 1;
                    sb_pool_valid_count <= pool_valid_v;

                end if;


                --------------------------------------------------------------
                -- POOL WRITE ADDRESS CHECK
                --------------------------------------------------------------

                if pool_we_o = '1' then

                    assert to_integer(pool_addr_o) = pool_wr_v
                        report "POOL_RAM write address/order mismatch"
                        severity failure;

                    pool_wr_v := pool_wr_v + 1;
                    sb_pool_writes <= pool_wr_v;

                end if;


                --------------------------------------------------------------
                -- POOL FC READ ADDRESS CHECK
                --------------------------------------------------------------

                if pool_re_o = '1' then

                    expected_i := pool_rd_v mod FC_INPUTS;

                    assert to_integer(pool_addr_o) = expected_i
                        report "POOL_RAM FC feature address mismatch"
                        severity failure;

                    pool_rd_v := pool_rd_v + 1;
                    sb_pool_reads <= pool_rd_v;

                end if;


                --------------------------------------------------------------
                -- FC WEIGHT ADDRESS CHECK
                --------------------------------------------------------------

                if fc_w_re_o = '1' then

                    assert to_integer(fc_w_addr_o) = fc_weight_rd_v
                        report "FC_WEIGHT_ROM address/order mismatch"
                        severity failure;

                    fc_weight_rd_v := fc_weight_rd_v + 1;
                    sb_fc_weight_reads <= fc_weight_rd_v;

                end if;


                --------------------------------------------------------------
                -- FC BIAS ADDRESS CHECK
                --------------------------------------------------------------

                if fc_b_re_o = '1' then

                    assert to_integer(fc_b_addr_o) = fc_bias_rd_v
                        report "FC_BIAS_ROM prefetch address/order mismatch"
                        severity failure;

                    fc_bias_rd_v := fc_bias_rd_v + 1;
                    sb_fc_bias_reads <= fc_bias_rd_v;

                end if;


                --------------------------------------------------------------
                -- MAC OPERATION COUNT
                --------------------------------------------------------------

                if mac_en_o = '1' then

                    mac_count_v := mac_count_v + 1;
                    sb_mac_count <= mac_count_v;

                    if fc_mode_o = '1' then

                        fc_mac_v := fc_mac_v + 1;
                        sb_fc_mac_count <= fc_mac_v;

                    else

                        conv_mac_v := conv_mac_v + 1;
                        sb_conv_mac_count <= conv_mac_v;

                    end if;

                end if;


                --------------------------------------------------------------
                -- ARGMAX CHECK
                --------------------------------------------------------------

                if argmax_en_o = '1' then

                    assert to_integer(class_idx_o) = argmax_count_v
                        report "Argmax class index/order mismatch"
                        severity failure;

                    argmax_count_v := argmax_count_v + 1;
                    sb_argmax_count <= argmax_count_v;

                end if;


                if done_o = '1' then

                    done_count_v := done_count_v + 1;
                    sb_done_count <= done_count_v;

                end if;


                if out_latch_en_o = '1' then

                    out_latch_v := out_latch_v + 1;
                    sb_out_latch_count <= out_latch_v;

                end if;


                if fc_mode_o = '1' then

                    assert busy_o = '1'
                        report "FC mode asserted while controller is not busy"
                        severity failure;

                end if;

            end if;

        end if;

    end process scoreboard;


    --------------------------------------------------------------------------
    -- TEST SEQUENCE
    --------------------------------------------------------------------------

    stimulus : process

        variable done_seen_v : boolean := false;

    begin

        -- Reset
        rst_n <= '0';

        wait for 4 * CLK_PERIOD;

        wait until rising_edge(clk);
        rst_n <= '1';


        -- Image loading begins
        wait for 2 * CLK_PERIOD;

        img_load_start_i <= '1';

        wait until rising_edge(clk);
        img_load_start_i <= '0';


        -- Image loading completes
        wait until rising_edge(clk);
        img_load_done_i <= '1';

        wait until rising_edge(clk);
        img_load_done_i <= '0';


        -- Wait for READY with timeout
        wait until ready_o = '1' for 100 us;

        if ready_o /= '1' then

            sim_done <= '1';

            assert false
                report "WATCHDOG TIMEOUT: ready_o did not become high after image load"
                severity failure;

            wait;

        end if;


        wait for 1 ns;

        assert busy_o = '0' and done_o = '0'
            report "Controller status incorrect before start"
            severity failure;


        -- Start inference
        start_i <= '1';

        wait until rising_edge(clk);
        start_i <= '0';


        -- Wait for DONE with timeout
        done_seen_v := false;

        for cycle_i in 0 to 23000 loop

            wait until rising_edge(clk);

            if done_o = '1' then

                wait for 1 ns;

                done_seen_v := true;

                exit;

            end if;

        end loop;


        if not done_seen_v then

            sim_done <= '1';

            assert false
                report "WATCHDOG TIMEOUT: controller did not complete inference"
                severity failure;

            wait;

        end if;


        -- Check return to IDLE
        wait until rising_edge(clk);

        wait for 1 ns;

        assert ready_o = '1' and busy_o = '0' and done_o = '0'
            report "Controller did not return to ready IDLE after S_DONE"
            severity failure;


        ----------------------------------------------------------------------
        -- FINAL ASSERTIONS
        ----------------------------------------------------------------------

        assert sb_conv_bias_reads = 4
            report "Expected exactly four CONV bias ROM reads"
            severity failure;

        assert sb_conv_bias_loads = 4
            report "Expected exactly four CONV bias register loads"
            severity failure;

        assert sb_conv_bias_acc_loads = CONV_POSITIONS
            report "Expected one four-PE bias load per convolution position"
            severity failure;

        assert sb_conv_mac_count = CONV_POSITIONS * CONV_KERNEL_ELEMS
            report "Unexpected convolution MAC count"
            severity failure;

        assert sb_fc_mac_count = FC_CLASSES * FC_INPUTS
            report "Unexpected FC MAC count"
            severity failure;

        assert sb_fmap_writes = FMAP_DEPTH
            report "Unexpected FMAP_RAM write count"
            severity failure;

        assert sb_fmap_reads = FMAP_DEPTH
            report "Unexpected FMAP_RAM pooling read count"
            severity failure;

        assert sb_pool_valid_count = FMAP_DEPTH
            report "Unexpected number of valid MaxPool samples"
            severity failure;

        assert sb_pool_writes = POOL_DEPTH
            report "Unexpected POOL_RAM write count"
            severity failure;

        assert sb_pool_reads = FC_CLASSES * FC_INPUTS
            report "Unexpected POOL_RAM FC read count"
            severity failure;

        assert sb_fc_weight_reads = FC_WEIGHT_DEPTH
            report "Unexpected FC_WEIGHT_ROM read count"
            severity failure;

        assert sb_fc_bias_reads = FC_CLASSES
            report "Expected one FC bias prefetch per class"
            severity failure;

        assert sb_fc_bias_acc_loads = FC_CLASSES
            report "Expected ten FC bias accumulator loads"
            severity failure;

        assert sb_mac_count =
            (CONV_POSITIONS * CONV_KERNEL_ELEMS) +
            (FC_CLASSES * FC_INPUTS)
            report "Unexpected total shared-PE MAC count"
            severity failure;

        assert sb_argmax_count = FC_CLASSES
            report "Expected ten Argmax comparisons"
            severity failure;

        assert sb_done_count = 1 and sb_out_latch_count = 1
            report "Expected one-cycle DONE and output-latch pulses"
            severity failure;


        ----------------------------------------------------------------------
        -- PASS
        ----------------------------------------------------------------------

        report
            "PASS: cnn_controller completed a full inference with all address and count checks."
            severity note;

        report
            "Counts: CONV MAC=6084, FC MAC=6760, total MAC=12844, FMAP writes/reads=2704, POOL writes=676, FC reads=6760."
            severity note;


        -- Stop clock generation.
        -- No more clock events means ModelSim run -all will terminate.
        sim_done <= '1';

        wait;

    end process stimulus;

end architecture sim;