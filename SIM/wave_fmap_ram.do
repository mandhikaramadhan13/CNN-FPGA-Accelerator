
# ============================================================
# FMAP_RAM WAVEFORM CONFIGURATION
# ============================================================

delete wave *


# ------------------------------------------------------------
# TEST CONTROL
# ------------------------------------------------------------
add wave -divider "TEST CONTROL"

add wave -radix unsigned sim:/tb_fmap_ram/test_phase
add wave sim:/tb_fmap_ram/clk


# ------------------------------------------------------------
# RAM CONTROL
# ------------------------------------------------------------
add wave -divider "RAM CONTROL"

add wave sim:/tb_fmap_ram/fmap_we
add wave sim:/tb_fmap_ram/fmap_re


# ------------------------------------------------------------
# GLOBAL ADDRESS
# ------------------------------------------------------------
add wave -divider "GLOBAL ADDRESS"

add wave -radix unsigned sim:/tb_fmap_ram/fmap_addr


# ------------------------------------------------------------
# WRITE DATA
# ------------------------------------------------------------
add wave -divider "WRITE DATA - SIGNED INT32"

add wave -radix decimal sim:/tb_fmap_ram/fmap_wr_data


# ------------------------------------------------------------
# READ DATA
# ------------------------------------------------------------
add wave -divider "READ DATA - SIGNED INT32"

add wave -radix decimal sim:/tb_fmap_ram/fmap_rd_data
add wave sim:/tb_fmap_ram/fmap_rd_valid


# ------------------------------------------------------------
# INTERNAL RAM REGISTER
# ------------------------------------------------------------
add wave -divider "MEGAWIZARD RAM"

add wave sim:/tb_fmap_ram/DUT/ram_clken
add wave sim:/tb_fmap_ram/DUT/ram_wren
add wave -radix hex sim:/tb_fmap_ram/DUT/ram_q
add wave sim:/tb_fmap_ram/DUT/rd_valid_reg
add wave sim:/tb_fmap_ram/DUT/invalid_read_reg


# ------------------------------------------------------------
# WAVEFORM CONFIGURATION
# ------------------------------------------------------------
configure wave -namecolwidth 240
configure wave -valuecolwidth 140
configure wave -justifyvalue left

update
