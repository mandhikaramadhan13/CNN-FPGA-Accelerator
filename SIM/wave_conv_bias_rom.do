
# ============================================================
# CONV_BIAS_ROM WAVEFORM CONFIGURATION
# ============================================================

delete wave *


# ------------------------------------------------------------
# TEST CONTROL
# ------------------------------------------------------------
add wave -divider "TEST CONTROL"

add wave -radix unsigned sim:/tb_conv_bias_rom/test_phase
add wave sim:/tb_conv_bias_rom/clk


# ------------------------------------------------------------
# ROM READ INTERFACE
# ------------------------------------------------------------
add wave -divider "ROM READ INTERFACE"

add wave sim:/tb_conv_bias_rom/conv_b_re

add wave -radix unsigned sim:/tb_conv_bias_rom/conv_b_addr

# Signed decimal output
add wave -radix decimal sim:/tb_conv_bias_rom/conv_b_data

add wave sim:/tb_conv_bias_rom/conv_b_valid


# ------------------------------------------------------------
# INTERNAL ROM REGISTER
# ------------------------------------------------------------
add wave -divider "INTERNAL ROM REGISTER"

# Raw 32-bit hexadecimal representation
add wave -radix hex sim:/tb_conv_bias_rom/DUT/rd_data_reg

add wave sim:/tb_conv_bias_rom/DUT/rd_valid_reg


# ------------------------------------------------------------
# WAVEFORM CONFIGURATION
# ------------------------------------------------------------
configure wave -namecolwidth 240
configure wave -valuecolwidth 120
configure wave -justifyvalue left

update
