# ------------------------------------------------------------
# INTERNAL MEGAWIZARD RAM
# ------------------------------------------------------------
add wave -divider "MEGAWIZARD RAM"

add wave sim:/tb_pool_ram/DUT/ip_clken

add wave sim:/tb_pool_ram/DUT/ip_wren

add wave sim:/tb_pool_ram/DUT/address_valid

add wave -radix hex sim:/tb_pool_ram/DUT/ip_q

add wave sim:/tb_pool_ram/DUT/rd_valid_reg

add wave sim:/tb_pool_ram/DUT/invalid_read_reg