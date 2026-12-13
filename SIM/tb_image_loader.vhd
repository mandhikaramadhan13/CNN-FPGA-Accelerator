
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_image_loader is
end entity tb_image_loader;


architecture sim of tb_image_loader is

    ----------------------------------------------------------------
    -- TESTBENCH CONSTANTS
    ----------------------------------------------------------------
    constant C_CLK_PERIOD : time := 20 ns;


    ----------------------------------------------------------------
    -- DUT SIGNALS
    ----------------------------------------------------------------
    signal clk   : std_logic := '0';
    signal rst_n : std_logic := '0';


    ----------------------------------------------------------------
    -- UART RX INPUT
    ----------------------------------------------------------------
    signal rx_data_i  : std_logic_vector(7 downto 0) :=
        (others => '0');

    signal rx_valid_i : std_logic := '0';

    signal rx_ready_o : std_logic;


    ----------------------------------------------------------------
    -- IMG_RAM WRITE INTERFACE
    ----------------------------------------------------------------
    signal img_we_o : std_logic;

    signal img_wr_addr_o : img_addr_t;

    signal img_data_o : pixel_t;


    ----------------------------------------------------------------
    -- IMAGE STATUS
    ----------------------------------------------------------------
    signal img_load_start_o : std_logic;

    signal img_load_done_o : std_logic;


    ----------------------------------------------------------------
    -- DETERMINISTIC TEST PIXEL GENERATOR
    ----------------------------------------------------------------
    function make_pixel(index : natural) return pixel_t is

        variable pixel_value : natural;

    begin

        pixel_value := (index * 73 + 29) mod 256;

        return to_unsigned(pixel_value, PIXEL_WIDTH);

    end function;


begin

    ----------------------------------------------------------------
    -- CLOCK GENERATOR: 50 MHz
    ----------------------------------------------------------------
    clk <= not clk after C_CLK_PERIOD / 2;


    ----------------------------------------------------------------
    -- DUT INSTANTIATION
    ----------------------------------------------------------------
    DUT: entity work.image_loader

        port map (

            clk => clk,
            rst_n => rst_n,

            rx_data_i  => rx_data_i,
            rx_valid_i => rx_valid_i,
            rx_ready_o => rx_ready_o,

            img_we_o      => img_we_o,
            img_wr_addr_o => img_wr_addr_o,
            img_data_o    => img_data_o,

            img_load_start_o => img_load_start_o,
            img_load_done_o  => img_load_done_o

        );


    ----------------------------------------------------------------
    -- TEST STIMULUS
    ----------------------------------------------------------------
    stim_proc: process


        ----------------------------------------------------------------
        -- PROCEDURE: SEND ONE PIXEL AND CHECK WRITE INTERFACE
        ----------------------------------------------------------------
        procedure send_pixel (

            constant index : in natural

        ) is

            variable expected_pixel : pixel_t;

        begin

            expected_pixel := make_pixel(index);


            --------------------------------------------------------
            -- PRESENT ONE VALID BYTE TO IMAGE LOADER
            --------------------------------------------------------
            wait until falling_edge(clk);

            rx_data_i <= std_logic_vector(expected_pixel);

            rx_valid_i <= '1';


            --------------------------------------------------------
            -- IMAGE LOADER ACCEPTS THE BYTE
            --------------------------------------------------------
            wait until rising_edge(clk);

            wait for 1 ns;


            --------------------------------------------------------
            -- CHECK READY
            --------------------------------------------------------
            assert rx_ready_o = '1'

                report "FAIL: RX_READY is not HIGH"

                severity failure;


            --------------------------------------------------------
            -- CHECK WRITE ENABLE
            --------------------------------------------------------
            assert img_we_o = '1'

                report "FAIL: IMG_WE was not asserted"

                severity failure;


            --------------------------------------------------------
            -- CHECK WRITE ADDRESS
            --------------------------------------------------------
            assert img_wr_addr_o =
                to_unsigned(index, IMG_ADDR_WIDTH)

                report "FAIL: Incorrect IMG_RAM write address"

                severity failure;


            --------------------------------------------------------
            -- CHECK PIXEL DATA
            --------------------------------------------------------
            assert img_data_o = expected_pixel

                report "FAIL: Incorrect IMG_RAM write data"

                severity failure;


            --------------------------------------------------------
            -- CHECK IMAGE START PULSE
            --------------------------------------------------------
            if index = 0 then

                assert img_load_start_o = '1'

                    report "FAIL: IMG_LOAD_START not asserted"

                    severity failure;

            else

                assert img_load_start_o = '0'

                    report "FAIL: Unexpected IMG_LOAD_START"

                    severity failure;

            end if;


            --------------------------------------------------------
            -- CHECK IMAGE DONE PULSE
            --------------------------------------------------------
            if index = IMG_PIXELS - 1 then

                assert img_load_done_o = '1'

                    report "FAIL: IMG_LOAD_DONE not asserted"

                    severity failure;

            else

                assert img_load_done_o = '0'

                    report "FAIL: IMG_LOAD_DONE asserted too early"

                    severity failure;

            end if;


            --------------------------------------------------------
            -- REPORT SELECTED PIXELS ONLY
            --------------------------------------------------------
            if (index = 0) or
               (index = 1) or
               (index = IMG_PIXELS - 2) or
               (index = IMG_PIXELS - 1) then

                report
                    "PASS: Pixel " &
                    integer'image(index) &
                    ", address = " &
                    integer'image(to_integer(img_wr_addr_o)) &
                    ", data = " &
                    integer'image(to_integer(img_data_o))

                    severity note;

            end if;


            --------------------------------------------------------
            -- DEASSERT UART VALID
            --------------------------------------------------------
            wait until falling_edge(clk);

            rx_valid_i <= '0';


            --------------------------------------------------------
            -- CHECK PULSE DEASSERTION
            --------------------------------------------------------
            wait until rising_edge(clk);

            wait for 1 ns;


            assert img_we_o = '0'

                report "FAIL: IMG_WE was not cleared"

                severity failure;


            assert img_load_start_o = '0'

                report "FAIL: IMG_LOAD_START was not a one-cycle pulse"

                severity failure;


            assert img_load_done_o = '0'

                report "FAIL: IMG_LOAD_DONE was not a one-cycle pulse"

                severity failure;


        end procedure;


    begin

        ----------------------------------------------------------------
        -- INITIAL RESET
        ----------------------------------------------------------------
        report "TEST 1: Initial reset"

            severity note;


        rst_n <= '0';

        rx_valid_i <= '0';

        rx_data_i <= (others => '0');


        for i in 0 to 4 loop

            wait until rising_edge(clk);

        end loop;


        wait until falling_edge(clk);

        rst_n <= '1';


        wait until rising_edge(clk);

        wait for 1 ns;


        assert rx_ready_o = '1'

            report "FAIL: RX_READY did not become HIGH"

            severity failure;


        assert img_we_o = '0'

            report "FAIL: IMG_WE active after reset"

            severity failure;


        report "PASS: Reset and ready interface"

            severity note;


        ----------------------------------------------------------------
        -- TEST 2: NO WRITE WITHOUT VALID DATA
        ----------------------------------------------------------------
        report "TEST 2: Idle without UART data"

            severity note;


        for i in 0 to 2 loop

            wait until rising_edge(clk);

            wait for 1 ns;


            assert img_we_o = '0'

                report "FAIL: Unexpected RAM write while idle"

                severity failure;

        end loop;


        report "PASS: No write without RX_VALID"

            severity note;


        ----------------------------------------------------------------
        -- TEST 3: LOAD ALL 784 PIXELS
        ----------------------------------------------------------------
        report "TEST 3: Load all 784 image pixels"

            severity note;


        for i in 0 to IMG_PIXELS - 1 loop

            send_pixel(i);

        end loop;


        report
            "PASS: All 784 pixels written to addresses 0 through 783"

            severity note;


        ----------------------------------------------------------------
        -- TEST 4: CHECK ADDRESS COUNTER RESTART
        ----------------------------------------------------------------
        report "TEST 4: Check next image address restart"

            severity note;


        send_pixel(0);


        report
            "PASS: Next image starts again at address 0"

            severity note;


        ----------------------------------------------------------------
        -- FINAL RESULT
        ----------------------------------------------------------------
        report "SUCCESS: IMAGE_LOADER verification passed!"

            severity note;


        wait;

    end process;


end architecture sim;
