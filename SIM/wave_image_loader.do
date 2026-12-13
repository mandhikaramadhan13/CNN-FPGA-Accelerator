
# ============================================================
# IMAGE LOADER WAVEFORM
# ============================================================

add wave -divider "SYSTEM"

add wave sim:/tb_image_loader/clk
add wave sim:/tb_image_loader/rst_n


# ============================================================
# UART RX INPUT
# ============================================================

add wave -divider "UART RX INPUT"

add wave -radix hex sim:/tb_image_loader/rx_data_i
add wave sim:/tb_image_loader/rx_valid_i
add wave sim:/tb_image_loader/rx_ready_o


# ============================================================
# IMG_RAM WRITE INTERFACE
# ============================================================

add wave -divider "IMG_RAM WRITE INTERFACE"

add wave sim:/tb_image_loader/img_we_o

add wave -radix unsigned sim:/tb_image_loader/img_wr_addr_o

add wave -radix unsigned sim:/tb_image_loader/img_data_o


# ============================================================
# IMAGE STATUS
# ============================================================

add wave -divider "IMAGE STATUS"

add wave sim:/tb_image_loader/img_load_start_o
add wave sim:/tb_image_loader/img_load_done_o


# ============================================================
# INTERNAL IMAGE LOADER
# ============================================================

add wave -divider "INTERNAL COUNTER"

add wave -radix unsigned sim:/tb_image_loader/DUT/pixel_count

add wave sim:/tb_image_loader/DUT/ready_int


# ============================================================
# DISPLAY
# ============================================================

wave zoom full
