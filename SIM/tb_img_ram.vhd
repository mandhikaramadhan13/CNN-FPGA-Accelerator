
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity tb_img_ram is
end entity tb_img_ram;


architecture sim of tb_img_ram is

    -- Clock
    signal clk : std_logic := '0';

    -- Test phase marker
    signal test_phase : integer := 0;

    -- Write interface
    signal img_we      : std_logic := '0';
    signal img_wr_addr : img_addr_t := (others => '0');
    signal img_data    : pixel_t := (others => '0');

    -- Read interface
    signal img_re      : std_logic := '0';
    signal img_rd_addr : img_addr_t := (others => '0');

    -- Output
    signal img_rd_data  : pixel_t;
    signal img_rd_valid : std_logic;

begin

    ----------------------------------------------------------------
    -- CLOCK GENERATION: 50 MHz
    ----------------------------------------------------------------
    clk <= not clk after 10 ns;


    ----------------------------------------------------------------
    -- DEVICE UNDER TEST
    ----------------------------------------------------------------
    DUT: entity work.img_ram
        port map (
            clk          => clk,

            img_we       => img_we,
            img_wr_addr  => img_wr_addr,
            img_data     => img_data,

            img_re       => img_re,
            img_rd_addr  => img_rd_addr,

            img_rd_data  => img_rd_data,
            img_rd_valid => img_rd_valid
        );


    ----------------------------------------------------------------
    -- TEST PROCESS
    ----------------------------------------------------------------
    stim_proc: process

        procedure clock_tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;

    begin

        ------------------------------------------------------------
        -- TEST 1: WRITE ADDRESS 0
        ------------------------------------------------------------
        test_phase <= 1;

        img_we      <= '1';
        img_wr_addr <= to_unsigned(0, IMG_ADDR_WIDTH);
        img_data    <= x"12";

        clock_tick;

        img_we <= '0';

        report "PASS: Write address 0, data = 0x12"
            severity note;


        ------------------------------------------------------------
        -- TEST 2: READ ADDRESS 0
        ------------------------------------------------------------
        test_phase <= 2;

        img_re      <= '1';
        img_rd_addr <= to_unsigned(0, IMG_ADDR_WIDTH);

        clock_tick;

        assert img_rd_valid = '1'
            report "FAIL: Read valid at address 0"
            severity failure;

        assert img_rd_data = x"12"
            report "FAIL: Read data at address 0"
            severity failure;

        report "PASS: Read address 0, data = 0x12"
            severity note;


        ------------------------------------------------------------
        -- TEST 3: DISABLE READ
        ------------------------------------------------------------
        test_phase <= 3;

        img_re <= '0';

        clock_tick;

        assert img_rd_valid = '0'
            report "FAIL: Read valid should be zero"
            severity failure;

        report "PASS: Read enable disabled"
            severity note;


        ------------------------------------------------------------
        -- TEST 4: WRITE ADDRESS 783
        ------------------------------------------------------------
        test_phase <= 4;

        img_we      <= '1';
        img_wr_addr <= to_unsigned(783, IMG_ADDR_WIDTH);
        img_data    <= x"A5";

        clock_tick;

        img_we <= '0';

        report "PASS: Write address 783, data = 0xA5"
            severity note;


        ------------------------------------------------------------
        -- TEST 5: READ ADDRESS 783
        ------------------------------------------------------------
        test_phase <= 5;

        img_re      <= '1';
        img_rd_addr <= to_unsigned(783, IMG_ADDR_WIDTH);

        clock_tick;

        assert img_rd_valid = '1'
            report "FAIL: Read valid at address 783"
            severity failure;

        assert img_rd_data = x"A5"
            report "FAIL: Read data at address 783"
            severity failure;

        report "PASS: Read address 783, data = 0xA5"
            severity note;


        ------------------------------------------------------------
        -- TEST 6: INVALID ADDRESS 784
        ------------------------------------------------------------
        test_phase <= 6;

        img_rd_addr <= to_unsigned(784, IMG_ADDR_WIDTH);

        clock_tick;

        assert img_rd_valid = '0'
            report "FAIL: Invalid address should not be valid"
            severity failure;

        assert img_rd_data = x"00"
            report "FAIL: Invalid address should return zero"
            severity failure;

        report "PASS: Invalid address 784 rejected"
            severity note;


        ------------------------------------------------------------
        -- TEST COMPLETED
        ------------------------------------------------------------
        test_phase <= 7;

        img_re <= '0';

        report "SUCCESS: IMG_RAM verification passed!"
            severity note;

        wait;

    end process;

end architecture sim;
