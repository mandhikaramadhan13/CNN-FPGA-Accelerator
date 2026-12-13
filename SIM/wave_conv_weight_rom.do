
# ============================================================
# CONV_WEIGHT_ROM WAVEFORM CONFIGURATION
# ============================================================

delete wave *


# ------------------------------------------------------------
# TEST CONTROL
# ------------------------------------------------------------
add wave -divider "TEST CONTROL"

add wave -radix unsigned sim:/tb_conv_weight_rom/test_phase
add wave sim:/tb_conv_weight_rom/clk


# ------------------------------------------------------------
# ROM READ INTERFACE
# ------------------------------------------------------------
add wave -divider "ROM READ INTERFACE"

add wave sim:/tb_conv_weight_rom/conv_w_re

add wave -radix unsigned sim:/tb_conv_weight_rom/conv_w_addr

add wave -radix hex sim:/tb_conv_weight_rom/conv_w_data

add wave sim:/tb_conv_weight_rom/conv_w_valid


# ------------------------------------------------------------
# FOUR FILTER WEIGHTS - SIGNED INT8
# ------------------------------------------------------------
add wave -divider "FILTER 0 - SIGNED INT8"
add wave -radix decimal sim:/tb_conv_weight_rom/filter0_weight

add wave -divider "FILTER 1 - SIGNED INT8"
add wave -radix decimal sim:/tb_conv_weight_rom/filter1_weight

add wave -divider "FILTER 2 - SIGNED INT8"
add wave -radix decimal sim:/tb_conv_weight_rom/filter2_weight

add wave -divider "FILTER 3 - SIGNED INT8"
add wave -radix decimal sim:/tb_conv_weight_rom/filter3_weight


# ------------------------------------------------------------
# INTERNAL ROM REGISTERS
# ------------------------------------------------------------
add wave -divider "INTERNAL ROM REGISTERS"

add wave -radix hex sim:/tb_conv_weight_rom/DUT/rd_data_reg

add wave sim:/tb_conv_weight_rom/DUT/rd_valid_reg


# ------------------------------------------------------------
# WAVEFORM CONFIGURATION
# ------------------------------------------------------------
configure wave -namecolwidth 240
configure wave -valuecolwidth 100
configure wave -justifyvalue left

update
