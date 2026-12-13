
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_uart_rx is
end entity tb_uart_rx;


architecture sim of tb_uart_rx is

    ----------------------------------------------------------------
    -- TESTBENCH CONSTANTS
    ----------------------------------------------------------------
    constant C_CLK_PERIOD : time := 20 ns;

    constant C_CLKS_PER_BIT : positive := 434;

    constant C_BIT_PERIOD : time :=
        C_CLK_PERIOD * C_CLKS_PER_BIT;


    ----------------------------------------------------------------
    -- DUT SIGNALS
    ----------------------------------------------------------------
    signal clk       : std_logic := '0';
    signal rst_n     : std_logic := '0';

    signal uart_rx_i : std_logic := '1';

    signal rx_data_o  : std_logic_vector(7 downto 0);
    signal rx_valid_o : std_logic;
    signal rx_ready_i : std_logic := '0';


begin

    ----------------------------------------------------------------
    -- CLOCK GENERATOR
    ----------------------------------------------------------------
    clk <= not clk after C_CLK_PERIOD / 2;


    ----------------------------------------------------------------
    -- DUT INSTANTIATION
    ----------------------------------------------------------------
    DUT: entity work.uart_rx

        generic map (

            G_CLKS_PER_BIT => C_CLKS_PER_BIT

        )

        port map (

            clk        => clk,
            rst_n      => rst_n,

            uart_rx_i  => uart_rx_i,

            rx_data_o  => rx_data_o,
            rx_valid_o => rx_valid_o,
            rx_ready_i => rx_ready_i

        );


    ----------------------------------------------------------------
    -- TEST PROCEDURE
    ----------------------------------------------------------------
    stim_proc: process

        procedure send_and_check (

            constant tx_byte  : in std_logic_vector(7 downto 0);

            constant stop_bit : in std_logic := '1'

        ) is

        begin

            --------------------------------------------------------
            -- HOLD READY LOW TO TEST BACKPRESSURE
            --------------------------------------------------------
            rx_ready_i <= '0';


            --------------------------------------------------------
            -- START BIT
            --------------------------------------------------------
            uart_rx_i <= '0';

            wait for C_BIT_PERIOD;


            --------------------------------------------------------
            -- TRANSMIT 8 DATA BITS, LSB FIRST
            --------------------------------------------------------
            for i in 0 to 7 loop

                uart_rx_i <= tx_byte(i);

                wait for C_BIT_PERIOD;

            end loop;


            --------------------------------------------------------
            -- STOP BIT
            --------------------------------------------------------
            uart_rx_i <= stop_bit;


            -- Wait until slightly after stop-bit midpoint
            wait for C_BIT_PERIOD / 2
                   + 5 * C_CLK_PERIOD;


            --------------------------------------------------------
            -- CHECK VALID STOP BIT
            --------------------------------------------------------
            if stop_bit = '1' then

                assert rx_valid_o = '1'

                    report "FAIL: RX_VALID was not asserted"

                    severity error;


                assert rx_data_o = tx_byte

                    report "FAIL: Received data does not match"

                    severity error;


                report "PASS: Received byte (decimal) = " &
                    integer'image(to_integer(unsigned(rx_data_o)))

                    severity note;


                ----------------------------------------------------
                -- TEST DATA HOLDING
                ----------------------------------------------------
                wait for 8 * C_CLK_PERIOD;


                assert rx_valid_o = '1'

                    report "FAIL: RX_VALID was not held"

                    severity error;


                assert rx_data_o = tx_byte

                    report "FAIL: RX_DATA changed before handshake"

                    severity error;


                ----------------------------------------------------
                -- RELEASE BYTE THROUGH HANDSHAKE
                ----------------------------------------------------
                rx_ready_i <= '1';

                wait for 3 * C_CLK_PERIOD;


                assert rx_valid_o = '0'

                    report "FAIL: RX_VALID did not clear"

                    severity error;


            else

                ----------------------------------------------------
                -- INVALID STOP BIT
                ----------------------------------------------------
                assert rx_valid_o = '0'

                    report "FAIL: Invalid stop bit was accepted"

                    severity error;


                report "PASS: Invalid stop bit rejected"

                    severity note;

            end if;


            --------------------------------------------------------
            -- COMPLETE REMAINING STOP-BIT TIME
            --------------------------------------------------------
            wait for C_BIT_PERIOD / 2
                   - 5 * C_CLK_PERIOD;


            uart_rx_i <= '1';

            rx_ready_i <= '0';

            wait for 5 * C_CLK_PERIOD;


        end procedure;


    begin

        ----------------------------------------------------------------
        -- INITIAL RESET
        ----------------------------------------------------------------
        rst_n <= '0';

        uart_rx_i <= '1';

        rx_ready_i <= '0';

        wait for 100 ns;

        rst_n <= '1';

        wait for 10 * C_CLK_PERIOD;


        ----------------------------------------------------------------
        -- TEST 1: FALSE START BIT
        ----------------------------------------------------------------
        report "TEST 1: False start detection"

            severity note;


        uart_rx_i <= '0';

        wait for 5 * C_CLK_PERIOD;

        uart_rx_i <= '1';

        wait for C_BIT_PERIOD;

        assert rx_valid_o = '0'

            report "FAIL: False start was accepted"

            severity error;


        report "PASS: False start rejected"

            severity note;


        wait for 5 * C_CLK_PERIOD;


        ----------------------------------------------------------------
        -- TEST 2: BYTE 0xA5
        ----------------------------------------------------------------
        report "TEST 2: Receive byte 0xA5"

            severity note;

        send_and_check(x"A5");


        ----------------------------------------------------------------
        -- TEST 3: BYTE 0x3C
        ----------------------------------------------------------------
        report "TEST 3: Receive byte 0x3C"

            severity note;

        send_and_check(x"3C");


        ----------------------------------------------------------------
        -- TEST 4: BYTE 0x00
        ----------------------------------------------------------------
        report "TEST 4: Receive byte 0x00"

            severity note;

        send_and_check(x"00");


        ----------------------------------------------------------------
        -- TEST 5: BYTE 0xFF
        ----------------------------------------------------------------
        report "TEST 5: Receive byte 0xFF"

            severity note;

        send_and_check(x"FF");


        ----------------------------------------------------------------
        -- TEST 6: INVALID STOP BIT
        ----------------------------------------------------------------
        report "TEST 6: Invalid stop bit"

            severity note;

        send_and_check(x"55", '0');


        ----------------------------------------------------------------
        -- FINAL RESULT
        ----------------------------------------------------------------
        report "SUCCESS: UART_RX verification passed!"

            severity note;


        wait;

    end process;


end architecture sim;
