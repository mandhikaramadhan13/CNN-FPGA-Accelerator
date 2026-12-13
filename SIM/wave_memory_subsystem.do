
# ============================================================
# MEMORY SUBSYSTEM WAVEFORM CONFIGURATION
# ============================================================

delete wave *


# ------------------------------------------------------------
# TEST CONTROL
# ------------------------------------------------------------
add wave -divider "TEST CONTROL"

add wave -radix unsigned sim:/tb_memory_subsystem/test_phase

add wave sim:/tb_memory_subsystem/clk


# ------------------------------------------------------------
# IMG_RAM
# ------------------------------------------------------------
add wave -divider "IMG_RAM"

add wave sim:/tb_memory_subsystem/img_we
add wave -radix unsigned sim:/tb_memory_subsystem/img_wr_addr
add wave -radix hex sim:/tb_memory_subsystem/img_data

add wave sim:/tb_memory_subsystem/img_re
add wave -radix unsigned sim:/tb_memory_subsystem/img_rd_addr
add wave -radix hex sim:/tb_memory_subsystem/img_rd_data
add wave sim:/tb_memory_subsystem/img_rd_valid


# ------------------------------------------------------------
# CONV_WEIGHT_ROM
# ------------------------------------------------------------
add wave -divider "CONV_WEIGHT_ROM"

add wave sim:/tb_memory_subsystem/conv_w_re

add wave -radix unsigned sim:/tb_memory_subsystem/conv_w_addr

add wave -radix hex sim:/tb_memory_subsystem/conv_w_data

add wave sim:/tb_memory_subsystem/conv_w_valid


# ------------------------------------------------------------
# CONV_BIAS_ROM
# ------------------------------------------------------------
add wave -divider "CONV_BIAS_ROM"

add wave sim:/tb_memory_subsystem/conv_b_re

add wave -radix unsigned sim:/tb_memory_subsystem/conv_b_addr

add wave -radix decimal sim:/tb_memory_subsystem/conv_b_data

add wave sim:/tb_memory_subsystem/conv_b_valid


# ------------------------------------------------------------
# FMAP_RAM
# ------------------------------------------------------------
add wave -divider "FMAP_RAM"

add wave sim:/tb_memory_subsystem/fmap_we
add wave sim:/tb_memory_subsystem/fmap_re

add wave -radix unsigned sim:/tb_memory_subsystem/fmap_addr

add wave -radix decimal sim:/tb_memory_subsystem/fmap_wr_data

add wave -radix decimal sim:/tb_memory_subsystem/fmap_rd_data

add wave sim:/tb_memory_subsystem/fmap_rd_valid


# ------------------------------------------------------------
# POOL_RAM
# ------------------------------------------------------------
add wave -divider "POOL_RAM"

add wave sim:/tb_memory_subsystem/pool_we
add wave sim:/tb_memory_subsystem/pool_re

add wave -radix unsigned sim:/tb_memory_subsystem/pool_addr

add wave -radix unsigned sim:/tb_memory_subsystem/pool_wr_data

add wave -radix unsigned sim:/tb_memory_subsystem/pool_rd_data

add wave sim:/tb_memory_subsystem/pool_rd_valid


# ------------------------------------------------------------
# FC_WEIGHT_ROM
# ------------------------------------------------------------
add wave -divider "FC_WEIGHT_ROM"

add wave sim:/tb_memory_subsystem/fc_w_re

add wave -radix unsigned sim:/tb_memory_subsystem/fc_w_addr

add wave -radix decimal sim:/tb_memory_subsystem/fc_w_data

add wave sim:/tb_memory_subsystem/fc_w_valid


# ------------------------------------------------------------
# FC_BIAS_ROM
# ------------------------------------------------------------
add wave -divider "FC_BIAS_ROM"

add wave sim:/tb_memory_subsystem/fc_b_re

add wave -radix unsigned sim:/tb_memory_subsystem/fc_b_addr

add wave -radix decimal sim:/tb_memory_subsystem/fc_b_data

add wave sim:/tb_memory_subsystem/fc_b_valid


# ------------------------------------------------------------
# WAVEFORM CONFIGURATION
# ------------------------------------------------------------
configure wave -namecolwidth 240

configure wave -valuecolwidth 130

configure wave -justifyvalue left

update
