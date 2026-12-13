# ============================================================================
# Stage 6.3 - CNN Controller Testbench
# ModelSim-Altera 10.1d
#
# Run from project root:
#   do SIM/run_tb_cnn_controller.do
#
# Also supports running while current directory is SIM.
# ============================================================================

transcript on

# Resolve folder location
set script_dir [file dirname [file normalize [info script]]]
set project_dir [file dirname $script_dir]

# Move to project root
cd $project_dir

# Recreate work library
if {[file exists work]} {
    vdel -lib work -all
}

vlib work
vmap work work

# Compile files
vcom -2008 RTL/common/cnn_pkg.vhd
vcom -2008 RTL/controller/cnn_controller.vhd
vcom -2008 SIM/tb_cnn_controller.vhd

# Load simulation
vsim -t 1ps work.tb_cnn_controller

# Display testbench signals
add wave -r sim:/tb_cnn_controller/*

# Run until testbench stops its clock
run -all

puts "=================================================="
puts "Stage 6.3 simulation has finished."
puts "Check transcript for PASS or FAIL."
puts "=================================================="