-- ============================================================================
-- Testbench : tb_cnn_top
-- Stage     : 6.4 - Top-Level Integration
--
-- Sends one complete 28x28 grayscale image over UART, waits for the image-ready
-- indication, presses the debounced start key, and verifies inference DONE.
--
-- The testbench is intended to run with the actual MegaWizard memory IP
-- entities compiled from QUARTUS_MEMORY_CHECKPOINT and FC MIF files in MEM_INIT.
-- The image payload is all zeros; this test checks integration/control flow,
-- not the numerical classification accuracy of a selected test image.
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity tb_cnn_top is
end entity tb_cnn_top;

architecture sim of tb_cnn_top is
    constant CLK_PERIOD : time := 20 ns;
    constant TB_UART_CLKS_PER_BIT : positive := 16;
    constant TB_DEBOUNCE_CYCLES : positive := 4;
    constant UART_BIT_PERIOD : time := CLK_PERIOD * TB_UART_CLKS_PER_BIT;

    signal clk      : std_logic := '0';
    signal sim_done : std_logic := '0';

    -- DE1 board inputs
    signal key      : std_logic_vector(3 downto 0) := (others => '1');
    signal uart_rxd : std_logic := '1';

    -- DE1 board outputs
    signal ledr : std_logic_vector(9 downto 0);
    signal hex0 : std_logic_vector(6 downto 0);

begin
    --------------------------------------------------------------------------
    -- Finite clock: stops after PASS or watchdog failure.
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
    -- Board-level top.
    --------------------------------------------------------------------------
    UUT : entity work.cnn_top
        generic map (
            G_UART_CLKS_PER_BIT => TB_UART_CLKS_PER_BIT,
            G_DEBOUNCE_CYCLES   => TB_DEBOUNCE_CYCLES
        )
        port map (
            CLOCK_50 => clk,
            KEY      => key,
            UART_RXD => uart_rxd,
            LEDR     => ledr,
            HEX0     => hex0
        );

    --------------------------------------------------------------------------
    -- UART image transfer and end-to-end control test.
    --------------------------------------------------------------------------
    stimulus : process
        procedure send_uart_byte(
            signal serial_line : out std_logic;
            constant byte_value : in std_logic_vector(7 downto 0)
        ) is
        begin
            -- UART start bit
            serial_line <= '0';
            wait for UART_BIT_PERIOD;

            -- Eight data bits, least-significant bit first
            for bit_index in 0 to 7 loop
                serial_line <= byte_value(bit_index);
                wait for UART_BIT_PERIOD;
            end loop;

            -- UART stop bit
            serial_line <= '1';
            wait for UART_BIT_PERIOD;
        end procedure;

        variable hex_is_binary : boolean;
    begin
        uart_rxd <= '1';
        key <= "1111";

        -- Active-low reset on KEY(0)
        key <= "1110";
        wait for 5 * CLK_PERIOD;
        key <= "1111";
        wait for 5 * CLK_PERIOD;

        assert ledr(0) = '1'
            report "UART image reception should be enabled after reset"
            severity failure;

        -- Send 784 pixels, row-major. Test payload is all-zero grayscale.
        for pixel_index in 0 to IMG_PIXELS - 1 loop
            send_uart_byte(uart_rxd, x"00");
        end loop;

        -- Wait for controller READY after the final registered IMG_RAM write.
        wait until ledr(1) = '1' for 20 ms;

        if ledr(1) /= '1' then
            sim_done <= '1';
            assert false
                report "WATCHDOG: image did not reach READY after 784 UART bytes"
                severity failure;
            wait;
        end if;

        assert ledr(0) = '1'
            report "UART image reception should remain enabled while idle/ready"
            severity failure;

        -- Press KEY(1), active-low. Hold long enough for debounce and pulse.
        key <= "1101";
        wait for (TB_DEBOUNCE_CYCLES + 12) * CLK_PERIOD;
        key <= "1111";

        -- Wait for the one-cycle inference done indication.
        wait until ledr(3) = '1' for 2 ms;

        if ledr(3) /= '1' then
            sim_done <= '1';
            assert false
                report "WATCHDOG: CNN inference did not assert DONE"
                severity failure;
            wait;
        end if;

        assert ledr(2) = '0'
            report "BUSY must be low during the DONE pulse"
            severity failure;

        -- Wait for the controller to return to READY/IDLE.
        wait until ledr(1) = '1' for 100 us;

        -- Allow combinational signals and concurrent assignments to settle.
        wait for 1 ns;

        assert ledr(1) = '1'
            report "Controller did not return to READY after inference"
            severity failure;

        assert ledr(0) = '1'
            report "Image reception should be re-enabled after inference"
            severity failure;

        -- Seven-segment output must contain only binary values.
        hex_is_binary := true;
        for i in hex0'range loop
            if (hex0(i) /= '0') and (hex0(i) /= '1') then
                hex_is_binary := false;
            end if;
        end loop;

        assert hex_is_binary
            report "HEX0 contains an unknown or high-impedance value"
            severity failure;

        report "PASS: cnn_top received 784 UART bytes, completed inference, and returned to READY."
            severity note;

        sim_done <= '1';
        wait;
    end process stimulus;

end architecture sim;
