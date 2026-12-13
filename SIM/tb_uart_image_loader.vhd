
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_uart_image_loader is
end entity tb_uart_image_loader;


architecture sim of tb_uart_image_loader is

    ----------------------------------------------------------------
    -- TESTBENCH CONFIGURATION
    ----------------------------------------------------------------
    constant C_CLK_PERIOD : time := 20 ns;

    -- Reduced value for faster integrated simulation.
    -- Individual UART RX was already tested at 434 clocks/bit.
    constant C_CLKS_PER_BIT : positive := 434;

    constant C_BIT_PERIOD : time :=
        C_CLK_PERIOD * C_CLKS_PER_BIT;


    ----------------------------------------------------------------
    -- SYSTEM
    ----------------------------------------------------------------
    signal clk   : std_logic := '0';
    signal rst_n : std_logic := '0';


    ----------------------------------------------------------------
    -- UART RX
    ----------------------------------------------------------------
    signal uart_rx_line : std_logic := '1';

    signal rx_data  : std_logic_vector(7 downto 0);
    signal rx_valid : std_logic;
    signal rx_ready : std_logic;


    ----------------------------------------------------------------
    -- IMAGE LOADER
    ----------------------------------------------------------------
    signal img_we      : std_logic;
    signal img_wr_addr : img_addr_t;
    signal img_data    : pixel_t;

    signal img_load_start : std_logic;
    signal img_load_done  : std_logic;


    ----------------------------------------------------------------
    -- IMG_RAM READ INTERFACE
    ----------------------------------------------------------------
    signal img_re      : std_logic := '0';
    signal img_rd_addr : img_addr_t := (others => '0');

    signal img_rd_data  : pixel_t;
    signal img_rd_valid : std_logic;


    ----------------------------------------------------------------
    -- VERIFICATION COUNTERS
    ----------------------------------------------------------------
    signal write_count : integer range 0 to IMG_PIXELS := 0;

    signal start_count : integer range 0 to 2 := 0;

    signal done_count : integer range 0 to 2 := 0;


    ----------------------------------------------------------------
    -- EXPECTED PIXEL GENERATOR
    ----------------------------------------------------------------
    function make_pixel(index : natural) return pixel_t is

        variable pixel_value : natural;

    begin

        pixel_value := (index * 73 + 29) mod 256;

        return to_unsigned(pixel_value, PIXEL_WIDTH);

    end function;


begin

    ----------------------------------------------------------------
    -- CLOCK GENERATOR
    ----------------------------------------------------------------
    clk <= not clk after C_CLK_PERIOD / 2;


    ----------------------------------------------------------------
    -- 1. UART RX
    ----------------------------------------------------------------
    U_UART_RX: entity work.uart_rx

        generic map (

            G_CLKS_PER_BIT => C_CLKS_PER_BIT

        )

        port map (

            clk        => clk,
            rst_n      => rst_n,

            uart_rx_i  => uart_rx_line,

            rx_data_o  => rx_data,
            rx_valid_o => rx_valid,
            rx_ready_i => rx_ready

        );


    ----------------------------------------------------------------
    -- 2. IMAGE LOADER
    ----------------------------------------------------------------
    U_IMAGE_LOADER: entity work.image_loader

        port map (

            clk   => clk,
            rst_n => rst_n,

            rx_data_i  => rx_data,
            rx_valid_i => rx_valid,
            rx_ready_o => rx_ready,

            img_we_o      => img_we,
            img_wr_addr_o => img_wr_addr,
            img_data_o    => img_data,

            img_load_start_o => img_load_start,
            img_load_done_o  => img_load_done

        );


    ----------------------------------------------------------------
    -- 3. IMG_RAM
    ----------------------------------------------------------------
    U_IMG_RAM: entity work.img_ram

        port map (

            clk => clk,

            img_we      => img_we,
            img_wr_addr => img_wr_addr,
            img_data    => img_data,

            img_re      => img_re,
            img_rd_addr => img_rd_addr,

            img_rd_data  => img_rd_data,
            img_rd_valid => img_rd_valid

        );


    ----------------------------------------------------------------
    -- 4. MONITOR IMAGE LOADER EVENTS
    ----------------------------------------------------------------
    monitor_proc: process(clk)

    begin

        if rising_edge(clk) then

            if rst_n = '0' then

                write_count <= 0;

                start_count <= 0;

                done_count <= 0;

            else

                if img_we = '1' then

                    if write_count < IMG_PIXELS then

                        write_count <= write_count + 1;

                    end if;

                end if;


                if img_load_start = '1' then

                    if start_count < 2 then

                        start_count <= start_count + 1;

                    end if;

                end if;


                if img_load_done = '1' then

                    if done_count < 2 then

                        done_count <= done_count + 1;

                    end if;

                end if;

            end if;

        end if;

    end process;


    ----------------------------------------------------------------
    -- 5. MAIN TEST STIMULUS
    ----------------------------------------------------------------
    stim_proc: process


        ------------------------------------------------------------
        -- UART BYTE TRANSMISSION PROCEDURE
        ------------------------------------------------------------
        procedure send_uart_byte (

            constant tx_byte :
                in std_logic_vector(7 downto 0)

        ) is

        begin

            -- Start bit
            wait until falling_edge(clk);

            uart_rx_line <= '0';

            wait for C_BIT_PERIOD;


            -- Eight data bits, LSB first
            for bit_i in 0 to 7 loop

                uart_rx_line <= tx_byte(bit_i);

                wait for C_BIT_PERIOD;

            end loop;


            -- Stop bit
            uart_rx_line <= '1';

            wait for C_BIT_PERIOD;

        end procedure;


    begin

        ----------------------------------------------------------------
        -- TEST 1: RESET
        ----------------------------------------------------------------
        report "TEST 1: Initial system reset"

            severity note;


        rst_n <= '0';

        uart_rx_line <= '1';

        img_re <= '0';


        for i in 0 to 5 loop

            wait until rising_edge(clk);

        end loop;


        wait until falling_edge(clk);

        rst_n <= '1';


        wait for 10 * C_CLK_PERIOD;


        assert rx_ready = '1'

            report "FAIL: Image Loader is not ready"

            severity failure;


        report "PASS: UART RX and Image Loader ready"

            severity note;


        ----------------------------------------------------------------
        -- TEST 2: SEND 784 PIXELS
        ----------------------------------------------------------------
        report "TEST 2: Send all 784 pixels through UART"

            severity note;


        for i in 0 to IMG_PIXELS - 1 loop

            send_uart_byte(
                std_logic_vector(make_pixel(i))
            );

        end loop;


        ----------------------------------------------------------------
        -- WAIT FOR FINAL WRITE AND STATUS PULSES
        ----------------------------------------------------------------
        for i in 0 to 4 loop

            wait until rising_edge(clk);

        end loop;


        wait for 1 ns;


        ----------------------------------------------------------------
        -- CHECK TOTAL WRITES
        ----------------------------------------------------------------
        assert write_count = IMG_PIXELS

            report "FAIL: Incorrect number of IMG_RAM writes"

            severity failure;


        assert start_count = 1

            report "FAIL: Incorrect IMG_LOAD_START count"

            severity failure;


        assert done_count = 1

            report "FAIL: Incorrect IMG_LOAD_DONE count"

            severity failure;


        report "PASS: Exactly 784 IMG_RAM writes"

            severity note;


        report "PASS: IMAGE LOAD START generated once"

            severity note;


        report "PASS: IMAGE LOAD DONE generated once"

            severity note;


        ----------------------------------------------------------------
        -- TEST 3: READ BACK ALL 784 PIXELS
        ----------------------------------------------------------------
        report "TEST 3: Read back all IMG_RAM locations"

            severity note;


        for i in 0 to IMG_PIXELS - 1 loop


            --------------------------------------------------------
            -- ISSUE RAM READ REQUEST
            --------------------------------------------------------
            wait until falling_edge(clk);

            img_rd_addr <=
                to_unsigned(i, IMG_ADDR_WIDTH);

            img_re <= '1';


            --------------------------------------------------------
            -- CHECK READ RESULT
            --------------------------------------------------------
            wait until rising_edge(clk);

            wait for 1 ns;


            assert img_rd_valid = '1'

                report "FAIL: IMG_RAM read valid missing"

                severity failure;


            assert img_rd_data = make_pixel(i)

                report "FAIL: IMG_RAM readback mismatch"

                severity failure;


            --------------------------------------------------------
            -- REPORT SELECTED ADDRESSES
            --------------------------------------------------------
            if (i = 0) or
               (i = 1) or
               (i = 782) or
               (i = 783) then

                report
                    "PASS: Readback address = " &
                    integer'image(i) &
                    ", data = " &
                    integer'image(to_integer(img_rd_data))

                    severity note;

            end if;


            --------------------------------------------------------
            -- DEASSERT READ ENABLE
            --------------------------------------------------------
            wait until falling_edge(clk);

            img_re <= '0';

        end loop;


        ----------------------------------------------------------------
        -- FINAL RESULT
        ----------------------------------------------------------------
        report
            "PASS: All 784 IMG_RAM locations verified"

            severity note;


        report
            "SUCCESS: UART_IMAGE_LOADER_INTEGRATION passed!"

            severity note;


        wait;

    end process;


end architecture sim;
