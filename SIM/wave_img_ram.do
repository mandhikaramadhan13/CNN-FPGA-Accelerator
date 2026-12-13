
# ------------------------------------------------------------
# INTERNAL MEGAWIZARD RAM
# ------------------------------------------------------------

add wave -divider "MEGAWIZARD RAM"

add wave sim:/tb_img_ram/DUT/ip_wren

add wave sim:/tb_img_ram/DUT/ip_rden

add wave sim:/tb_img_ram/DUT/wr_addr_valid

add wave sim:/tb_img_ram/DUT/rd_addr_valid

add wave -radix hex sim:/tb_img_ram/DUT/ip_q

add wave sim:/tb_img_ram/DUT/rd_valid_reg

add wave sim:/tb_img_ram/DUT/invalid_read_reg
