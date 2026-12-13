# ------------------------------------------------------------
# INTERNAL MEGAWIZARD ROM
# ------------------------------------------------------------
add wave -divider "MEGAWIZARD ROM"

add wave sim:/tb_fc_weight_rom/DUT/ip_clken

add wave sim:/tb_fc_weight_rom/DUT/address_valid

add wave -radix hex sim:/tb_fc_weight_rom/DUT/ip_q

add wave sim:/tb_fc_weight_rom/DUT/rd_valid_reg

add wave sim:/tb_fc_weight_rom/DUT/invalid_read_reg