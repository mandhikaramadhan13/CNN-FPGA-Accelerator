
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_memory_subsystem is
end entity tb_memory_subsystem;


architecture sim of tb_memory_subsystem is

    ----------------------------------------------------------------
    -- CLOCK AND TEST CONTROL
    ----------------------------------------------------------------
    signal clk : std_logic := '0';

    signal test_phase : integer := 0;


    ----------------------------------------------------------------
    -- IMG_RAM
    ----------------------------------------------------------------
    signal img_we : std_logic := '0';
    signal img_wr_addr : img_addr_t := (others => '0');
    signal img_data : pixel_t := (others => '0');

    signal img_re : std_logic := '0';
    signal img_rd_addr : img_addr_t := (others => '0');

    signal img_rd_data : pixel_t;
    signal img_rd_valid : std_logic;


    ----------------------------------------------------------------
    -- CONV_WEIGHT_ROM
    ----------------------------------------------------------------
    signal conv_w_re : std_logic := '0';
    signal conv_w_addr : conv_weight_addr_t := (others => '0');

    signal conv_w_data : std_logic_vector(31 downto 0);
    signal conv_w_valid : std_logic;


    ----------------------------------------------------------------
    -- CONV_BIAS_ROM
    ----------------------------------------------------------------
    signal conv_b_re : std_logic := '0';
    signal conv_b_addr : conv_bias_addr_t := (others => '0');

    signal conv_b_data : bias_t;
    signal conv_b_valid : std_logic;


    ----------------------------------------------------------------
    -- FMAP_RAM
    ----------------------------------------------------------------
    signal fmap_we : std_logic := '0';
    signal fmap_re : std_logic := '0';

    signal fmap_addr : fmap_addr_t := (others => '0');
    signal fmap_wr_data : fmap_t := (others => '0');

    signal fmap_rd_data : fmap_t;
    signal fmap_rd_valid : std_logic;


    ----------------------------------------------------------------
    -- POOL_RAM
    ----------------------------------------------------------------
    signal pool_we : std_logic := '0';
    signal pool_re : std_logic := '0';

    signal pool_addr : pool_addr_t := (others => '0');
    signal pool_wr_data : pool_t := (others => '0');

    signal pool_rd_data : pool_t;
    signal pool_rd_valid : std_logic;


    ----------------------------------------------------------------
    -- FC_WEIGHT_ROM
    ----------------------------------------------------------------
    signal fc_w_re : std_logic := '0';
    signal fc_w_addr : fc_weight_addr_t := (others => '0');

    signal fc_w_data : weight_t;
    signal fc_w_valid : std_logic;


    ----------------------------------------------------------------
    -- FC_BIAS_ROM
    ----------------------------------------------------------------
    signal fc_b_re : std_logic := '0';
    signal fc_b_addr : fc_bias_addr_t := (others => '0');

    signal fc_b_data : bias_t;
    signal fc_b_valid : std_logic;


    ----------------------------------------------------------------
    -- EXPECTED CONVOLUTION WEIGHTS
    ----------------------------------------------------------------
    type conv_word_array_t is array (
        0 to CONV_KERNEL_ELEMS - 1
    ) of std_logic_vector(31 downto 0);

    constant EXPECTED_CONV_WORDS : conv_word_array_t := (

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


    ----------------------------------------------------------------
    -- EXPECTED CONVOLUTION BIASES
    ----------------------------------------------------------------
    type conv_bias_array_t is array (
        0 to CONV_FILTERS - 1
    ) of integer;

    constant EXPECTED_CONV_BIASES : conv_bias_array_t := (
        -936, -96, 7472, 2320
    );


    ----------------------------------------------------------------
    -- FMAP TEST DATA
    ----------------------------------------------------------------
    type fmap_addr_array_t is array (0 to 2) of integer;

    constant TEST_FMAP_ADDR : fmap_addr_array_t := (
        0, 676, 2703
    );

    type fmap_data_array_t is array (0 to 2) of fmap_t;

    constant EXPECTED_FMAP_DATA : fmap_data_array_t := (
        to_signed(42, ACC_WIDTH),
        to_signed(-7, ACC_WIDTH),
        to_signed(-2147483647 - 1, ACC_WIDTH)
    );


    ----------------------------------------------------------------
    -- POOL TEST DATA
    ----------------------------------------------------------------
    type pool_addr_array_t is array (0 to 2) of integer;

    constant TEST_POOL_ADDR : pool_addr_array_t := (
        0, 241, 675
    );

    type pool_data_array_t is array (0 to 2) of pool_t;

    constant EXPECTED_POOL_DATA : pool_data_array_t := (
        to_unsigned(0, POOL_DATA_WIDTH),
        to_unsigned(128, POOL_DATA_WIDTH),
        to_unsigned(255, POOL_DATA_WIDTH)
    );


    ----------------------------------------------------------------
    -- FC_WEIGHT SAMPLE DATA
    ----------------------------------------------------------------
    type fc_addr_array_t is array (0 to 5) of integer;

    constant TEST_FC_ADDR : fc_addr_array_t := (
        0, 1, 675, 676, 6084, 6759
    );

    type fc_byte_array_t is array (0 to 5) of
        std_logic_vector(7 downto 0);

    constant EXPECTED_FC_DATA : fc_byte_array_t := (
        x"FF", x"F7", x"FB", x"0B", x"00", x"FA"
    );


    ----------------------------------------------------------------
    -- FC_BIAS EXPECTED VALUES
    ----------------------------------------------------------------
    type fc_bias_array_t is array (
        0 to FC_CLASSES - 1
    ) of integer;

    constant EXPECTED_FC_BIASES : fc_bias_array_t := (
        -50, 1278, 241, -926, -259,
        1276, -318, 1115, -1919, -625
    );


begin

    ----------------------------------------------------------------
    -- CLOCK GENERATION: 50 MHz
    ----------------------------------------------------------------
    clk <= not clk after 10 ns;


    ----------------------------------------------------------------
    -- MEMORY SUBSYSTEM DUT
    ----------------------------------------------------------------
    DUT: entity work.memory_subsystem

        port map (

            clk => clk,

            -- IMG_RAM
            img_we => img_we,
            img_wr_addr => img_wr_addr,
            img_data => img_data,
            img_re => img_re,
            img_rd_addr => img_rd_addr,
            img_rd_data => img_rd_data,
            img_rd_valid => img_rd_valid,

            -- CONV_WEIGHT_ROM
            conv_w_re => conv_w_re,
            conv_w_addr => conv_w_addr,
            conv_w_data => conv_w_data,
            conv_w_valid => conv_w_valid,

            -- CONV_BIAS_ROM
            conv_b_re => conv_b_re,
            conv_b_addr => conv_b_addr,
            conv_b_data => conv_b_data,
            conv_b_valid => conv_b_valid,

            -- FMAP_RAM
            fmap_we => fmap_we,
            fmap_re => fmap_re,
            fmap_addr => fmap_addr,
            fmap_wr_data => fmap_wr_data,
            fmap_rd_data => fmap_rd_data,
            fmap_rd_valid => fmap_rd_valid,

            -- POOL_RAM
            pool_we => pool_we,
            pool_re => pool_re,
            pool_addr => pool_addr,
            pool_wr_data => pool_wr_data,
            pool_rd_data => pool_rd_data,
            pool_rd_valid => pool_rd_valid,

            -- FC_WEIGHT_ROM
            fc_w_re => fc_w_re,
            fc_w_addr => fc_w_addr,
            fc_w_data => fc_w_data,
            fc_w_valid => fc_w_valid,

            -- FC_BIAS_ROM
            fc_b_re => fc_b_re,
            fc_b_addr => fc_b_addr,
            fc_b_data => fc_b_data,
            fc_b_valid => fc_b_valid

        );


    ----------------------------------------------------------------
    -- MAIN TEST PROCESS
    ----------------------------------------------------------------
    stim_proc: process

        procedure clock_tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;


    begin

        -- Wait for HEX-based ROM initialization
        wait for 2 ns;


        ------------------------------------------------------------
        -- TEST 1: IMG_RAM THROUGH MEMORY SUBSYSTEM
        ------------------------------------------------------------
        test_phase <= 1;


        -- Write two pixels
        img_we <= '1';

        img_wr_addr <= to_unsigned(0, IMG_ADDR_WIDTH);
        img_data <= x"AA";

        clock_tick;

        img_wr_addr <= to_unsigned(783, IMG_ADDR_WIDTH);
        img_data <= x"55";

        clock_tick;


        -- Read first pixel
        img_we <= '0';
        img_re <= '1';

        img_rd_addr <= to_unsigned(0, IMG_ADDR_WIDTH);

        clock_tick;

        assert img_rd_valid = '1'
            report "FAIL: IMG_RAM address 0 valid"
            severity failure;

        assert img_rd_data = x"AA"
            report "FAIL: IMG_RAM address 0 data"
            severity failure;


        -- Read last pixel
        img_rd_addr <= to_unsigned(783, IMG_ADDR_WIDTH);

        clock_tick;

        assert img_rd_valid = '1'
            report "FAIL: IMG_RAM address 783 valid"
            severity failure;

        assert img_rd_data = x"55"
            report "FAIL: IMG_RAM address 783 data"
            severity failure;

        img_re <= '0';

        report "PASS: IMG_RAM subsystem connection"
            severity note;


        ------------------------------------------------------------
        -- TEST 2: CONV_WEIGHT_ROM
        ------------------------------------------------------------
        test_phase <= 2;

        conv_w_re <= '1';

        for i in 0 to CONV_KERNEL_ELEMS - 1 loop

            conv_w_addr <= to_unsigned(
                i, CONV_W_ADDR_WIDTH
            );

            clock_tick;

            assert conv_w_valid = '1'
                report "FAIL: CONV_WEIGHT_ROM valid"
                severity failure;

            assert conv_w_data = EXPECTED_CONV_WORDS(i)
                report "FAIL: CONV_WEIGHT_ROM data"
                severity failure;

        end loop;

        conv_w_re <= '0';

        report "PASS: CONV_WEIGHT_ROM subsystem connection"
            severity note;


        ------------------------------------------------------------
        -- TEST 3: CONV_BIAS_ROM
        ------------------------------------------------------------
        test_phase <= 3;

        conv_b_re <= '1';

        for i in 0 to CONV_FILTERS - 1 loop

            conv_b_addr <= to_unsigned(
                i, CONV_B_ADDR_WIDTH
            );

            clock_tick;

            assert conv_b_valid = '1'
                report "FAIL: CONV_BIAS_ROM valid"
                severity failure;

            assert conv_b_data =
                to_signed(EXPECTED_CONV_BIASES(i), ACC_WIDTH)

                report "FAIL: CONV_BIAS_ROM data"
                severity failure;

        end loop;

        conv_b_re <= '0';

        report "PASS: CONV_BIAS_ROM subsystem connection"
            severity note;


        ------------------------------------------------------------
        -- TEST 4: FMAP_RAM
        ------------------------------------------------------------
        test_phase <= 4;

        fmap_we <= '1';

        -- Write three global addresses
        for i in 0 to 2 loop

            fmap_addr <= to_unsigned(
                TEST_FMAP_ADDR(i), FMAP_ADDR_WIDTH
            );

            fmap_wr_data <= EXPECTED_FMAP_DATA(i);

            clock_tick;

        end loop;


        -- Read back three addresses
        fmap_we <= '0';
        fmap_re <= '1';

        for i in 0 to 2 loop

            fmap_addr <= to_unsigned(
                TEST_FMAP_ADDR(i), FMAP_ADDR_WIDTH
            );

            clock_tick;

            assert fmap_rd_valid = '1'
                report "FAIL: FMAP_RAM valid"
                severity failure;

            assert fmap_rd_data = EXPECTED_FMAP_DATA(i)
                report "FAIL: FMAP_RAM data"
                severity failure;

        end loop;

        fmap_re <= '0';

        report "PASS: FMAP_RAM subsystem connection"
            severity note;


        ------------------------------------------------------------
        -- TEST 5: POOL_RAM
        ------------------------------------------------------------
        test_phase <= 5;

        pool_we <= '1';

        -- Write three global addresses
        for i in 0 to 2 loop

            pool_addr <= to_unsigned(
                TEST_POOL_ADDR(i), POOL_ADDR_WIDTH
            );

            pool_wr_data <= EXPECTED_POOL_DATA(i);

            clock_tick;

        end loop;


        -- Read back three addresses
        pool_we <= '0';
        pool_re <= '1';

        for i in 0 to 2 loop

            pool_addr <= to_unsigned(
                TEST_POOL_ADDR(i), POOL_ADDR_WIDTH
            );

            clock_tick;

            assert pool_rd_valid = '1'
                report "FAIL: POOL_RAM valid"
                severity failure;

            assert pool_rd_data = EXPECTED_POOL_DATA(i)
                report "FAIL: POOL_RAM data"
                severity failure;

        end loop;

        pool_re <= '0';

        report "PASS: POOL_RAM subsystem connection"
            severity note;


        ------------------------------------------------------------
        -- TEST 6: FC_WEIGHT_ROM
        ------------------------------------------------------------
        test_phase <= 6;

        fc_w_re <= '1';

        for i in 0 to 5 loop

            fc_w_addr <= to_unsigned(
                TEST_FC_ADDR(i), FC_W_ADDR_WIDTH
            );

            clock_tick;

            assert fc_w_valid = '1'
                report "FAIL: FC_WEIGHT_ROM valid"
                severity failure;

            assert std_logic_vector(fc_w_data) =
                EXPECTED_FC_DATA(i)

                report "FAIL: FC_WEIGHT_ROM data"
                severity failure;

        end loop;

        fc_w_re <= '0';

        report "PASS: FC_WEIGHT_ROM subsystem connection"
            severity note;


        ------------------------------------------------------------
        -- TEST 7: FC_BIAS_ROM
        ------------------------------------------------------------
        test_phase <= 7;

        fc_b_re <= '1';

        for i in 0 to FC_CLASSES - 1 loop

            fc_b_addr <= to_unsigned(
                i, FC_B_ADDR_WIDTH
            );

            clock_tick;

            assert fc_b_valid = '1'
                report "FAIL: FC_BIAS_ROM valid"
                severity failure;

            assert fc_b_data =
                to_signed(EXPECTED_FC_BIASES(i), ACC_WIDTH)

                report "FAIL: FC_BIAS_ROM data"
                severity failure;

        end loop;

        fc_b_re <= '0';

        report "PASS: FC_BIAS_ROM subsystem connection"
            severity note;


        ------------------------------------------------------------
        -- TEST COMPLETED
        ------------------------------------------------------------
        test_phase <= 8;


        report "SUCCESS: MEMORY_SUBSYSTEM verification passed!"
            severity note;


        wait;

    end process;

end architecture sim;
