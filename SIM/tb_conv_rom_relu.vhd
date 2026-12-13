
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_conv_rom_relu is
end entity tb_conv_rom_relu;


architecture sim of tb_conv_rom_relu is

    ------------------------------------------------------------
    -- CLOCK AND RESET
    ------------------------------------------------------------
    signal clk : std_logic := '0';
    signal rst_n : std_logic := '0';


    ------------------------------------------------------------
    -- CONV WEIGHT ROM INTERFACE
    ------------------------------------------------------------
    signal conv_w_re : std_logic := '0';

    signal conv_w_addr : conv_weight_addr_t :=
        (others => '0');

    signal conv_w_data : std_logic_vector(31 downto 0);

    signal conv_w_valid : std_logic;


    ------------------------------------------------------------
    -- CONV BIAS ROM INTERFACE
    ------------------------------------------------------------
    signal conv_b_re : std_logic := '0';

    signal conv_b_addr : conv_bias_addr_t :=
        (others => '0');

    signal conv_b_data : bias_t;

    signal conv_b_valid : std_logic;


    ------------------------------------------------------------
    -- MAC CONTROL
    ------------------------------------------------------------
    signal clr_acc_i : std_logic := '0';

    signal load_bias_i : std_logic := '0';

    signal mac_en_i : std_logic := '0';


    ------------------------------------------------------------
    -- RELU CONTROL
    ------------------------------------------------------------
    signal relu_en_i : std_logic := '0';


    ------------------------------------------------------------
    -- PIXEL INPUT
    ------------------------------------------------------------
    signal pixel_i : pixel_t := to_unsigned(1, PIXEL_WIDTH);


    ------------------------------------------------------------
    -- FOUR BIAS REGISTERS
    ------------------------------------------------------------
    signal bias_array_i :
        acc_array_t(0 to CONV_FILTERS - 1)
        := (others => (others => '0'));


    ------------------------------------------------------------
    -- FOUR MAC OUTPUTS
    ------------------------------------------------------------
    signal acc_array_o :
        acc_array_t(0 to CONV_FILTERS - 1);


    ------------------------------------------------------------
    -- FOUR RELU OUTPUTS
    ------------------------------------------------------------
    signal relu_array_o :
        fmap_array_t(0 to CONV_FILTERS - 1);


begin

    ------------------------------------------------------------
    -- 50 MHz CLOCK
    ------------------------------------------------------------
    clk <= not clk after 10 ns;


    ------------------------------------------------------------
    -- MODULE 1: CONV WEIGHT ROM
    ------------------------------------------------------------
    U_CONV_WEIGHT_ROM: entity work.conv_weight_rom

        port map (

            clk => clk,

            conv_w_re => conv_w_re,

            conv_w_addr => conv_w_addr,

            conv_w_data => conv_w_data,

            conv_w_valid => conv_w_valid

        );


    ------------------------------------------------------------
    -- MODULE 2: CONV BIAS ROM
    ------------------------------------------------------------
    U_CONV_BIAS_ROM: entity work.conv_bias_rom

        port map (

            clk => clk,

            conv_b_re => conv_b_re,

            conv_b_addr => conv_b_addr,

            conv_b_data => conv_b_data,

            conv_b_valid => conv_b_valid

        );


    ------------------------------------------------------------
    -- MODULE 3: FOUR PARALLEL MAC PE
    ------------------------------------------------------------
    U_CONV_PE_ARRAY: entity work.conv_pe_array

        port map (

            clk => clk,

            rst_n => rst_n,

            clr_acc_i => clr_acc_i,

            load_bias_i => load_bias_i,

            mac_en_i => mac_en_i,

            pixel_i => pixel_i,

            packed_weight_i => conv_w_data,

            bias_array_i => bias_array_i,

            acc_array_o => acc_array_o

        );


    ------------------------------------------------------------
    -- MODULE 4: RELU
    ------------------------------------------------------------
    U_RELU: entity work.relu_unit

        port map (

            relu_en_i => relu_en_i,

            acc_array_i => acc_array_o,

            relu_array_o => relu_array_o

        );


    ------------------------------------------------------------
    -- MAIN TEST PROCESS
    ------------------------------------------------------------
    stimulus: process

    begin

        --------------------------------------------------------
        -- TEST 1: INITIAL RESET
        --------------------------------------------------------
        report "====================================";
        report "TEST 1: Initial reset";

        rst_n <= '0';

        wait until rising_edge(clk);
        wait for 1 ns;

        assert acc_array_o(0) = to_signed(0, ACC_WIDTH)
            report "FAIL: PE0 reset"
            severity failure;

        assert acc_array_o(1) = to_signed(0, ACC_WIDTH)
            report "FAIL: PE1 reset"
            severity failure;

        assert acc_array_o(2) = to_signed(0, ACC_WIDTH)
            report "FAIL: PE2 reset"
            severity failure;

        assert acc_array_o(3) = to_signed(0, ACC_WIDTH)
            report "FAIL: PE3 reset"
            severity failure;

        report "PASS: All MAC accumulators reset";


        --------------------------------------------------------
        -- TEST 2: SYNCHRONOUS BIAS ROM READ
        --------------------------------------------------------
        report "TEST 2: Read four biases from ROM";

        wait until falling_edge(clk);

        rst_n <= '1';

        for i in 0 to CONV_FILTERS - 1 loop

            -- Issue bias ROM read request
            conv_b_re <= '1';

            conv_b_addr <= to_unsigned(
                i,
                CONV_B_ADDR_WIDTH
            );

            -- Wait for synchronous ROM output
            wait until rising_edge(clk);
            wait for 1 ns;

            assert conv_b_valid = '1'
                report "FAIL: Bias ROM valid signal"
                severity failure;

            -- Capture ROM output
            bias_array_i(i) <= conv_b_data;

            case i is

                when 0 =>
                    assert conv_b_data =
                        to_signed(-936, ACC_WIDTH)
                        report "FAIL: Bias 0 incorrect"
                        severity failure;

                when 1 =>
                    assert conv_b_data =
                        to_signed(-96, ACC_WIDTH)
                        report "FAIL: Bias 1 incorrect"
                        severity failure;

                when 2 =>
                    assert conv_b_data =
                        to_signed(7472, ACC_WIDTH)
                        report "FAIL: Bias 2 incorrect"
                        severity failure;

                when 3 =>
                    assert conv_b_data =
                        to_signed(2320, ACC_WIDTH)
                        report "FAIL: Bias 3 incorrect"
                        severity failure;

                when others =>
                    null;

            end case;

            report "PASS: Bias address = "
                & integer'image(i);

            wait until falling_edge(clk);

            conv_b_re <= '0';

        end loop;


        --------------------------------------------------------
        -- TEST 3: LOAD BIASES INTO FOUR MAC PE
        --------------------------------------------------------
        report "TEST 3: Load ROM biases into MAC PE";

        load_bias_i <= '1';

        wait until rising_edge(clk);
        wait for 1 ns;

        assert acc_array_o(0) = to_signed(-936, ACC_WIDTH)
            report "FAIL: PE0 bias load"
            severity failure;

        assert acc_array_o(1) = to_signed(-96, ACC_WIDTH)
            report "FAIL: PE1 bias load"
            severity failure;

        assert acc_array_o(2) = to_signed(7472, ACC_WIDTH)
            report "FAIL: PE2 bias load"
            severity failure;

        assert acc_array_o(3) = to_signed(2320, ACC_WIDTH)
            report "FAIL: PE3 bias load"
            severity failure;

        report "PASS: All four ROM biases loaded";

        wait until falling_edge(clk);

        load_bias_i <= '0';


        --------------------------------------------------------
        -- TEST 4: READ NINE WEIGHT WORDS FROM ROM
        -- EXECUTE NINE MAC OPERATIONS
        --------------------------------------------------------
        report "TEST 4: Read weights and execute convolution";

        for k in 0 to CONV_KERNEL_ELEMS - 1 loop

            ----------------------------------------------------
            -- ISSUE SYNCHRONOUS ROM READ
            ----------------------------------------------------
            conv_w_re <= '1';

            conv_w_addr <= to_unsigned(
                k,
                CONV_W_ADDR_WIDTH
            );

            wait until rising_edge(clk);
            wait for 1 ns;


            ----------------------------------------------------
            -- CHECK ROM VALID
            ----------------------------------------------------
            assert conv_w_valid = '1'
                report "FAIL: Weight ROM valid at address "
                    & integer'image(k)
                severity failure;


            ----------------------------------------------------
            -- ENABLE MAC AFTER WEIGHT IS AVAILABLE
            --
            -- ROM output remains stable after read enable
            -- is deasserted.
            ----------------------------------------------------
            conv_w_re <= '0';

            mac_en_i <= '1';


            ----------------------------------------------------
            -- MAC CONSUMES CURRENT WEIGHT ON NEXT CLOCK
            ----------------------------------------------------
            wait until rising_edge(clk);
            wait for 1 ns;

            mac_en_i <= '0';

            report "PASS: ROM weight and MAC address = "
                & integer'image(k);


            if k < CONV_KERNEL_ELEMS - 1 then

                wait until falling_edge(clk);

            end if;

        end loop;


        --------------------------------------------------------
        -- TEST 5: VERIFY FINAL CONVOLUTION RESULTS
        --------------------------------------------------------
        report "TEST 5: Verify four convolution results";


        -- Pixel input = 1 for all nine positions

        assert acc_array_o(0) = to_signed(-683, ACC_WIDTH)
            report "FAIL: PE0 convolution result"
            severity failure;

        assert acc_array_o(1) = to_signed(123, ACC_WIDTH)
            report "FAIL: PE1 convolution result"
            severity failure;

        assert acc_array_o(2) = to_signed(7506, ACC_WIDTH)
            report "FAIL: PE2 convolution result"
            severity failure;

        assert acc_array_o(3) = to_signed(2447, ACC_WIDTH)
            report "FAIL: PE3 convolution result"
            severity failure;


        report "PASS: Four convolution results correct";


        --------------------------------------------------------
        -- TEST 6: ENABLE RELU
        --------------------------------------------------------
        report "TEST 6: Apply ReLU";


        relu_en_i <= '1';

        wait for 1 ns;


        assert relu_array_o(0) = to_signed(0, FMAP_WIDTH)
            report "FAIL: PE0 ReLU"
            severity failure;

        assert relu_array_o(1) = to_signed(123, FMAP_WIDTH)
            report "FAIL: PE1 ReLU"
            severity failure;

        assert relu_array_o(2) = to_signed(7506, FMAP_WIDTH)
            report "FAIL: PE2 ReLU"
            severity failure;

        assert relu_array_o(3) = to_signed(2447, FMAP_WIDTH)
            report "FAIL: PE3 ReLU"
            severity failure;


        report "PASS: All four ReLU outputs correct";


        --------------------------------------------------------
        -- TEST 7: INVALID WEIGHT ROM ADDRESS
        --------------------------------------------------------
        report "TEST 7: Invalid weight address rejection";

        wait until falling_edge(clk);

        conv_w_re <= '1';

        conv_w_addr <= to_unsigned(
            CONV_KERNEL_ELEMS,
            CONV_W_ADDR_WIDTH
        );

        wait until rising_edge(clk);
        wait for 1 ns;

        assert conv_w_valid = '0'
            report "FAIL: Invalid weight address accepted"
            severity failure;

        assert conv_w_data = x"00000000"
            report "FAIL: Invalid weight data not zero"
            severity failure;

        report "PASS: Invalid weight address rejected";


        --------------------------------------------------------
        -- ALL TESTS COMPLETED
        --------------------------------------------------------
        report "====================================";

        report "SUCCESS: CONV_ROM_DATAPATH VERIFICATION PASSED!";

        report "====================================";

        wait;

    end process;

end architecture sim;
