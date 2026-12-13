
# ============================================================
# UART + IMAGE LOADER + IMG_RAM
# ============================================================

add wave -divider "SYSTEM"

add wave sim:/tb_uart_image_loader/clk
add wave sim:/tb_uart_image_loader/rst_n


# ============================================================
# UART SERIAL INPUT
# ============================================================

add wave -divider "UART SERIAL"

add wave sim:/tb_uart_image_loader/uart_rx_line

add wave -radix hex sim:/tb_uart_image_loader/rx_data

add wave sim:/tb_uart_image_loader/rx_valid

add wave sim:/tb_uart_image_loader/rx_ready


# ============================================================
# IMAGE LOADER WRITE INTERFACE
# ============================================================

add wave -divider "IMG_RAM WRITE"

add wave sim:/tb_uart_image_loader/img_we

add wave -radix unsigned sim:/tb_uart_image_loader/img_wr_addr

add wave -radix unsigned sim:/tb_uart_image_loader/img_data


# ============================================================
# IMAGE STATUS
# ============================================================

add wave -divider "IMAGE STATUS"

add wave sim:/tb_uart_image_loader/img_load_start

add wave sim:/tb_uart_image_loader/img_load_done


# ============================================================
# IMAGE LOADER INTERNAL
# ============================================================

add wave -divider "IMAGE LOADER INTERNAL"

add wave -radix unsigned sim:/tb_uart_image_loader/U_IMAGE_LOADER/pixel_count

add wave sim:/tb_uart_image_loader/U_IMAGE_LOADER/ready_int


# ============================================================
# IMG_RAM READ INTERFACE
# ============================================================

add wave -divider "IMG_RAM READBACK"

add wave sim:/tb_uart_image_loader/img_re

add wave -radix unsigned sim:/tb_uart_image_loader/img_rd_addr

add wave -radix unsigned sim:/tb_uart_image_loader/img_rd_data

add wave sim:/tb_uart_image_loader/img_rd_valid


# ============================================================
# VERIFICATION COUNTERS
# ============================================================

add wave -divider "TEST COUNTERS"

add wave -radix unsigned sim:/tb_uart_image_loader/write_count

add wave -radix unsigned sim:/tb_uart_image_loader/start_count

add wave -radix unsigned sim:/tb_uart_image_loader/done_count


wave zoom full
