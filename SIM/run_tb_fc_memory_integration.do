# ============================================================================
# Questa/ModelSim script - Stage 5.3 FC memory + PE0 integration test
# Run this script from the Project_CNN_Accelerator root directory.
# The precompiled Altera simulation library 'altera_mf' must be mapped.
# ============================================================================

# Confirm that the MegaWizard MIF paths resolve from the current directory.
if {![file exists "MEM_INIT/fc_weight_rom.mif"]} {
    puts "ERROR: MEM_INIT/fc_weight_rom.mif not found. Run this script from project root."
    return
}
if {![file exists "MEM_INIT/fc_bias_rom.mif"]} {
    puts "ERROR: MEM_INIT/fc_bias_rom.mif not found. Run this script from project root."
    return
}

# Create/reuse the work library.
if {![file isdirectory "work"]} {
    vlib work
}
vmap work work

# Compile package first.
vcom -2008 -work work RTL/common/cnn_pkg.vhd

# Compile the generated MegaWizard IP entities before their wrappers.
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/pool_ram_ip.vhd
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/fc_weight_rom_ip.vhd
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/fc_bias_rom_ip.vhd

# Compile memory wrappers and arithmetic datapath.
vcom -2008 -work work RTL/memory/pool_ram.vhd
vcom -2008 -work work RTL/memory/fc_weight_rom.vhd
vcom -2008 -work work RTL/memory/fc_bias_rom.vhd
vcom -2008 -work work RTL/datapath/mac_pe.vhd
vcom -2008 -work work RTL/datapath/fc_engine.vhd

# Compile and run the integration testbench.
vcom -2008 -work work SIM/tb_fc_memory_integration.vhd
vsim -voptargs=+acc work.tb_fc_memory_integration

add wave -divider "Clock and reset"
add wave sim:/tb_fc_memory_integration/clk
add wave sim:/tb_fc_memory_integration/rst_n
add wave -divider "POOL_RAM interface"
add wave sim:/tb_fc_memory_integration/pool_we
add wave sim:/tb_fc_memory_integration/pool_re
add wave sim:/tb_fc_memory_integration/pool_addr
add wave sim:/tb_fc_memory_integration/pool_wr_data
add wave sim:/tb_fc_memory_integration/pool_rd_data
add wave sim:/tb_fc_memory_integration/pool_rd_valid
add wave -divider "FC ROM interfaces"
add wave sim:/tb_fc_memory_integration/fc_w_re
add wave sim:/tb_fc_memory_integration/fc_w_addr
add wave sim:/tb_fc_memory_integration/fc_w_data
add wave sim:/tb_fc_memory_integration/fc_w_valid
add wave sim:/tb_fc_memory_integration/fc_b_re
add wave sim:/tb_fc_memory_integration/fc_b_addr
add wave sim:/tb_fc_memory_integration/fc_b_data
add wave sim:/tb_fc_memory_integration/fc_b_valid
add wave -divider "FC PE0"
add wave sim:/tb_fc_memory_integration/load_bias_i
add wave sim:/tb_fc_memory_integration/mac_en_i
add wave sim:/tb_fc_memory_integration/feature_i
add wave sim:/tb_fc_memory_integration/weight_i
add wave sim:/tb_fc_memory_integration/bias_i
add wave sim:/tb_fc_memory_integration/logit_o

run -all
