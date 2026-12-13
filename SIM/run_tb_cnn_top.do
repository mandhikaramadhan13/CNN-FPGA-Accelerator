# ============================================================================
# Stage 6.4 - Top-Level Integration Test
# ModelSim-Altera 10.1d / Quartus II 13.0sp1
#
# Run from Project_CNN_Accelerator root:
#   do SIM/run_tb_cnn_top.do
#
# Prerequisites:
#   QUARTUS_MEMORY_CHECKPOINT/
#     img_ram_ip.vhd, fmap_ram_ip.vhd, pool_ram_ip.vhd,
#     fc_weight_rom_ip.vhd, fc_bias_rom_ip.vhd
#   MEM_INIT/
#     fc_weight_rom.mif, fc_bias_rom.mif
#   The ModelSim-Altera altera_mf simulation library must be mapped.
# ============================================================================

transcript on
catch {quit -sim}

# Resolve project root from this script's location.
set script_dir [file dirname [file normalize [info script]]]
set project_dir [file dirname $script_dir]
cd $project_dir

set required_files [list \
    RTL/common/cnn_pkg.vhd \
    RTL/input/uart_rx.vhd \
    RTL/input/image_loader.vhd \
    RTL/controller/cnn_controller.vhd \
    RTL/memory/img_ram.vhd \
    RTL/memory/fmap_ram.vhd \
    RTL/memory/pool_ram.vhd \
    RTL/memory/conv_weight_rom.vhd \
    RTL/memory/conv_bias_rom.vhd \
    RTL/memory/fc_weight_rom.vhd \
    RTL/memory/fc_bias_rom.vhd \
    RTL/memory/memory_subsystem.vhd \
    RTL/datapath/mac_pe.vhd \
    RTL/datapath/conv_pe_array.vhd \
    RTL/datapath/relu_unit.vhd \
    RTL/datapath/maxpool_2x2.vhd \
    RTL/datapath/requantizer.vhd \
    RTL/datapath/argmax.vhd \
    RTL/datapath/sevenseg_decoder.vhd \
    RTL/datapath/cnn_datapath.vhd \
    RTL/top/cnn_top.vhd \
    SIM/tb_cnn_top.vhd \
    QUARTUS_MEMORY_CHECKPOINT/img_ram_ip.vhd \
    QUARTUS_MEMORY_CHECKPOINT/fmap_ram_ip.vhd \
    QUARTUS_MEMORY_CHECKPOINT/pool_ram_ip.vhd \
    QUARTUS_MEMORY_CHECKPOINT/fc_weight_rom_ip.vhd \
    QUARTUS_MEMORY_CHECKPOINT/fc_bias_rom_ip.vhd \
    MEM_INIT/fc_weight_rom.mif \
    MEM_INIT/fc_bias_rom.mif \
]

foreach f $required_files {
    if {![file exists $f]} {
        puts "ERROR: Required file not found: $f"
        puts "Check project folder structure and run this script from the project root."
        return
    }
}

# Rebuild work library to avoid mixing stale compile units.
if {[file isdirectory work]} {
    catch {vdel -lib work -all}
}
vlib work
vmap work work

puts "============================================================"
puts "STAGE 6.4: COMPILING MEMORY IP AND RTL"
puts "============================================================"

# 1. Shared package.
vcom -2008 -work work RTL/common/cnn_pkg.vhd

# 2. Actual MegaWizard-generated IP entities.
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/img_ram_ip.vhd
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/fmap_ram_ip.vhd
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/pool_ram_ip.vhd
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/fc_weight_rom_ip.vhd
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/fc_bias_rom_ip.vhd

# 3. Memory wrappers and subsystem.
vcom -2008 -work work RTL/memory/img_ram.vhd
vcom -2008 -work work RTL/memory/fmap_ram.vhd
vcom -2008 -work work RTL/memory/pool_ram.vhd
vcom -2008 -work work RTL/memory/conv_weight_rom.vhd
vcom -2008 -work work RTL/memory/conv_bias_rom.vhd
vcom -2008 -work work RTL/memory/fc_weight_rom.vhd
vcom -2008 -work work RTL/memory/fc_bias_rom.vhd
vcom -2008 -work work RTL/memory/memory_subsystem.vhd

# 4. Datapath.
vcom -2008 -work work RTL/datapath/mac_pe.vhd
vcom -2008 -work work RTL/datapath/conv_pe_array.vhd
vcom -2008 -work work RTL/datapath/relu_unit.vhd
vcom -2008 -work work RTL/datapath/maxpool_2x2.vhd
vcom -2008 -work work RTL/datapath/requantizer.vhd
vcom -2008 -work work RTL/datapath/argmax.vhd
vcom -2008 -work work RTL/datapath/sevenseg_decoder.vhd
vcom -2008 -work work RTL/datapath/cnn_datapath.vhd

# 5. Input, controller, top, and testbench.
vcom -2008 -work work RTL/input/uart_rx.vhd
vcom -2008 -work work RTL/input/image_loader.vhd
vcom -2008 -work work RTL/controller/cnn_controller.vhd
vcom -2008 -work work RTL/top/cnn_top.vhd
vcom -2008 -work work SIM/tb_cnn_top.vhd

puts "============================================================"
puts "STAGE 6.4: STARTING TOP-LEVEL SIMULATION"
puts "One full image is sent via UART (784 bytes, all-zero test image)."
puts "============================================================"

vsim -voptargs=+acc -L altera_mf -L lpm work.tb_cnn_top

view wave
delete wave *

add wave -divider {Board-level signals}
add wave sim:/tb_cnn_top/clk
add wave sim:/tb_cnn_top/key
add wave sim:/tb_cnn_top/uart_rxd
add wave -radix binary sim:/tb_cnn_top/ledr
add wave -radix binary sim:/tb_cnn_top/hex0

add wave -divider {Top-level status and button conditioning}
add wave sim:/tb_cnn_top/UUT/start_pulse_reg
add wave sim:/tb_cnn_top/UUT/image_accept_enable
add wave sim:/tb_cnn_top/UUT/ready_status
add wave sim:/tb_cnn_top/UUT/busy_status
add wave sim:/tb_cnn_top/UUT/done_status

add wave -divider {UART and Image Loader}
add wave sim:/tb_cnn_top/UUT/uart_valid
add wave sim:/tb_cnn_top/UUT/uart_ready
add wave sim:/tb_cnn_top/UUT/img_we
add wave -radix unsigned sim:/tb_cnn_top/UUT/img_wr_addr
add wave sim:/tb_cnn_top/UUT/img_load_start
add wave sim:/tb_cnn_top/UUT/img_load_done

add wave -divider {Controller memory requests}
add wave -radix unsigned sim:/tb_cnn_top/UUT/img_addr
add wave sim:/tb_cnn_top/UUT/img_re
add wave -radix unsigned sim:/tb_cnn_top/UUT/conv_w_addr
add wave sim:/tb_cnn_top/UUT/conv_w_re
add wave -radix unsigned sim:/tb_cnn_top/UUT/fmap_addr
add wave sim:/tb_cnn_top/UUT/fmap_we
add wave sim:/tb_cnn_top/UUT/fmap_re
add wave -radix unsigned sim:/tb_cnn_top/UUT/pool_addr
add wave sim:/tb_cnn_top/UUT/pool_we
add wave sim:/tb_cnn_top/UUT/pool_re
add wave -radix unsigned sim:/tb_cnn_top/UUT/fc_w_addr
add wave sim:/tb_cnn_top/UUT/fc_w_re

add wave -divider {Datapath controls}
add wave sim:/tb_cnn_top/UUT/mac_en
add wave sim:/tb_cnn_top/UUT/fc_mode
add wave sim:/tb_cnn_top/UUT/load_bias
add wave sim:/tb_cnn_top/UUT/pool_en
add wave sim:/tb_cnn_top/UUT/argmax_en

wave zoom full
run -all
wave zoom full

puts "============================================================"
puts "STAGE 6.4 SIMULATION RETURNED. CHECK FOR PASS OR ASSERTION FAILURE."
puts "============================================================"
