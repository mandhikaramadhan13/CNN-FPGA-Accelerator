
# ============================================================
# UART RX WAVEFORM
# ============================================================

add wave -divider "SYSTEM"

add wave sim:/tb_uart_rx/clk
add wave sim:/tb_uart_rx/rst_n


# ============================================================
# UART INPUT
# ============================================================

add wave -divider "UART SERIAL INPUT"

add wave sim:/tb_uart_rx/uart_rx_i


# ============================================================
# UART OUTPUT INTERFACE
# ============================================================

add wave -divider "UART RX OUTPUT"

add wave -radix hex sim:/tb_uart_rx/rx_data_o

add wave sim:/tb_uart_rx/rx_valid_o

add wave sim:/tb_uart_rx/rx_ready_i


# ============================================================
# INTERNAL SYNCHRONIZER
# ============================================================

add wave -divider "INPUT SYNCHRONIZER"

add wave sim:/tb_uart_rx/DUT/rx_meta

add wave sim:/tb_uart_rx/DUT/rx_sync


# ============================================================
# FSM AND COUNTERS
# ============================================================

add wave -divider "UART RX FSM"

add wave sim:/tb_uart_rx/DUT/state

add wave -radix unsigned sim:/tb_uart_rx/DUT/clk_count

add wave -radix unsigned sim:/tb_uart_rx/DUT/bit_index


# ============================================================
# INTERNAL DATA
# ============================================================

add wave -divider "DATA SHIFT REGISTER"

add wave -radix hex sim:/tb_uart_rx/DUT/shift_reg

add wave -radix hex sim:/tb_uart_rx/DUT/rx_data_reg


# ============================================================
# DISPLAY
# ============================================================

wave zoom full
