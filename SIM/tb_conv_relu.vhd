
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_conv_relu is
end entity tb_conv_relu;


architecture sim of tb_conv_relu is


    ------------------------------------------------------------
    -- CLOCK AND RESET
    ------------------------------------------------------------
    signal clk : std_logic := '0';

    signal rst_n : std_logic := '0';


    ------------------------------------------------------------
    -- CONVOLUTION CONTROL
    ------------------------------------------------------------
    signal clr_acc_i : std_logic := '0';

    signal load_bias_i : std_logic := '0';

    signal mac_en_i : std_logic := '0';


    ------------------------------------------------------------
    -- RELU CONTROL
    ------------------------------------------------------------
    signal relu_en_i : std_logic := '0';


    ------------------------------------------------------------
    -- SHARED PIXEL INPUT
    ------------------------------------------------------------
    signal pixel_i : pixel_t := (others => '0');


    ------------------------------------------------------------
    -- PACKED WEIGHT INPUT
    ------------------------------------------------------------
    signal packed_weight_i :
        std_logic_vector(
            CONV_FILTERS * WEIGHT_WIDTH - 1 downto 0
        ) := (others => '0');


    ------------------------------------------------------------
    -- FOUR BIAS INPUTS
    ------------------------------------------------------------
    signal bias_array_i :
        acc_array_t(0 to CONV_FILTERS - 1)
        := (others => (others => '0'));


    ------------------------------------------------------------
    -- FOUR MAC ACCUMULATOR OUTPUTS
    ------------------------------------------------------------
    signal acc_array_o :
        acc_array_t(0 to CONV_FILTERS - 1);


    ------------------------------------------------------------
    -- FOUR RELU OUTPUTS
    ------------------------------------------------------------
    signal relu_array_o :
        fmap_array_t(0 to CONV_FILTERS - 1);


    ------------------------------------------------------------
    -- NINE PACKED WEIGHT WORDS
    -- Values taken from conv_weight_rom.hex
    ------------------------------------------------------------
    type packed_word_array_t is array (
        0 to CONV_KERNEL_ELEMS - 1
    ) of std_logic_vector(
        CONV_FILTERS * WEIGHT_WIDTH - 1 downto 0
    );


    constant ROM_WORDS : packed_word_array_t := (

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


begin


    ------------------------------------------------------------
    -- CLOCK GENERATOR
    -- 50 MHz = 20 ns
    ------------------------------------------------------------
    clk <= not clk after 10 ns;


    ------------------------------------------------------------
    -- MODULE 1: FOUR PARALLEL MAC PE
    ------------------------------------------------------------
    U_CONV_PE_ARRAY: entity work.conv_pe_array

        port map (

            clk => clk,

            rst_n => rst_n,

            clr_acc_i => clr_acc_i,

            load_bias_i => load_bias_i,

            mac_en_i => mac_en_i,

            pixel_i => pixel_i,

            packed_weight_i => packed_weight_i,

            bias_array_i => bias_array_i,

            acc_array_o => acc_array_o

        );


    ------------------------------------------------------------
    -- MODULE 2: FOUR PARALLEL RELU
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


        for i in 0 to CONV_FILTERS - 1 loop

            assert acc_array_o(i) = to_signed(0, ACC_WIDTH)

                report "FAIL: MAC accumulator reset incorrect"

                severity failure;

        end loop;


        report "PASS: All four MAC accumulators reset";


        --------------------------------------------------------
        -- TEST 2: LOAD FOUR CONVOLUTION BIASES
        --------------------------------------------------------
        report "TEST 2: Load convolution biases";


        wait until falling_edge(clk);

        rst_n <= '1';

        load_bias_i <= '1';


        bias_array_i(0) <= to_signed(-936, ACC_WIDTH);

        bias_array_i(1) <= to_signed(-96, ACC_WIDTH);

        bias_array_i(2) <= to_signed(7472, ACC_WIDTH);

        bias_array_i(3) <= to_signed(2320, ACC_WIDTH);


        wait until rising_edge(clk);

        wait for 1 ns;


        assert acc_array_o(0) = to_signed(-936, ACC_WIDTH)

            report "FAIL: PE0 bias incorrect"

            severity failure;


        assert acc_array_o(1) = to_signed(-96, ACC_WIDTH)

            report "FAIL: PE1 bias incorrect"

            severity failure;


        assert acc_array_o(2) = to_signed(7472, ACC_WIDTH)

            report "FAIL: PE2 bias incorrect"

            severity failure;


        assert acc_array_o(3) = to_signed(2320, ACC_WIDTH)

            report "FAIL: PE3 bias incorrect"

            severity failure;


        report "PASS: Four biases loaded";


        --------------------------------------------------------
        -- TEST 3: NINE MAC OPERATIONS
        -- ONE COMPLETE 3x3 CONVOLUTION WINDOW
        --------------------------------------------------------
        report "TEST 3: Execute nine convolution MAC operations";


        wait until falling_edge(clk);

        load_bias_i <= '0';

        mac_en_i <= '1';

        pixel_i <= to_unsigned(1, PIXEL_WIDTH);


        for k in 0 to CONV_KERNEL_ELEMS - 1 loop

            ----------------------------------------------------
            -- Present next packed weight word
            ----------------------------------------------------
            packed_weight_i <= ROM_WORDS(k);

            wait until rising_edge(clk);

            wait for 1 ns;

            report "PASS: MAC operation completed, k = "
                & integer'image(k);

            if k < CONV_KERNEL_ELEMS - 1 then

                wait until falling_edge(clk);

            end if;

        end loop;


        --------------------------------------------------------
        -- DISABLE MAC AFTER NINE OPERATIONS
        --------------------------------------------------------
        wait until falling_edge(clk);

        mac_en_i <= '0';

        wait for 1 ns;


        --------------------------------------------------------
        -- VERIFY FOUR FINAL ACCUMULATORS
        --------------------------------------------------------
        report "TEST 4: Verify final convolution results";


        assert acc_array_o(0) = to_signed(-683, ACC_WIDTH)

            report "FAIL: PE0 final convolution incorrect"

            severity failure;


        assert acc_array_o(1) = to_signed(123, ACC_WIDTH)

            report "FAIL: PE1 final convolution incorrect"

            severity failure;


        assert acc_array_o(2) = to_signed(7506, ACC_WIDTH)

            report "FAIL: PE2 final convolution incorrect"

            severity failure;


        assert acc_array_o(3) = to_signed(2447, ACC_WIDTH)

            report "FAIL: PE3 final convolution incorrect"

            severity failure;


        report "PASS: All four convolution results correct";


        --------------------------------------------------------
        -- TEST 5: RELU DISABLED
        --------------------------------------------------------
        report "TEST 5: ReLU disabled";


        relu_en_i <= '0';

        wait for 1 ns;


        for i in 0 to CONV_FILTERS - 1 loop

            assert relu_array_o(i) = to_signed(0, FMAP_WIDTH)

                report "FAIL: ReLU disabled output incorrect"

                severity failure;

        end loop;


        report "PASS: ReLU disabled outputs zero";


        --------------------------------------------------------
        -- TEST 6: RELU ENABLED
        --------------------------------------------------------
        report "TEST 6: ReLU enabled";


        relu_en_i <= '1';

        wait for 1 ns;


        --------------------------------------------------------
        -- EXPECTED OUTPUT:
        --
        -- PE0: max(0, -683)  = 0
        -- PE1: max(0, 123)   = 123
        -- PE2: max(0, 7506)  = 7506
        -- PE3: max(0, 2447)  = 2447
        --------------------------------------------------------
        assert relu_array_o(0) = to_signed(0, FMAP_WIDTH)

            report "FAIL: PE0 ReLU result incorrect"

            severity failure;


        assert relu_array_o(1) = to_signed(123, FMAP_WIDTH)

            report "FAIL: PE1 ReLU result incorrect"

            severity failure;


        assert relu_array_o(2) = to_signed(7506, FMAP_WIDTH)

            report "FAIL: PE2 ReLU result incorrect"

            severity failure;


        assert relu_array_o(3) = to_signed(2447, FMAP_WIDTH)

            report "FAIL: PE3 ReLU result incorrect"

            severity failure;


        report "PASS: All four ReLU outputs correct";


        --------------------------------------------------------
        -- ALL TESTS COMPLETED
        --------------------------------------------------------
        report "====================================";

        report "SUCCESS: CONVOLUTION + RELU INTEGRATION PASSED!";

        report "====================================";


        wait;


    end process;


end architecture sim;
