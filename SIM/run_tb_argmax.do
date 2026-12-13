# ============================================================================
# Questa / ModelSim script: Argmax unit test
# Run from the CNN project root directory.
# This script opens the Wave window, adds useful top-level and DUT signals,
# runs the finite self-checking testbench, and zooms to the captured interval.
# ============================================================================

transcript on

# Create the work library only if it does not already exist.
if {![file isdirectory work]} {
    vlib work
}
vmap work work

# Compile in dependency order.
vcom -2008 -work work RTL/common/cnn_pkg.vhd
vcom -2008 -work work RTL/datapath/argmax.vhd
vcom -2008 -work work SIM/tb_argmax.vhd

# Load the testbench with access to internal DUT signals for waveform viewing.
vsim -voptargs=+acc work.tb_argmax

# Explicitly open and populate the Wave window.
view wave
add wave -divider "Clock and reset"
add wave sim:/tb_argmax/clk
add wave sim:/tb_argmax/rst_n
add wave sim:/tb_argmax/tb_done
add wave sim:/tb_argmax/test_step

add wave -divider "Argmax controls and inputs"
add wave sim:/tb_argmax/argmax_init_i
add wave sim:/tb_argmax/argmax_en_i
add wave -radix unsigned sim:/tb_argmax/class_idx_i
add wave -radix decimal sim:/tb_argmax/current_logit_i

add wave -divider "Argmax outputs"
add wave -radix unsigned sim:/tb_argmax/best_class_o
add wave -radix decimal sim:/tb_argmax/max_logit_o

add wave -divider "Internal DUT registers"
add wave -radix decimal sim:/tb_argmax/DUT/max_logit_reg
add wave -radix unsigned sim:/tb_argmax/DUT/best_class_reg

# Improve readability of the waveform pane.
configure wave -namecolwidth 260
configure wave -valuecolwidth 120

# Run until the testbench stops its clock and no scheduled events remain.
run -all

# Fit the complete simulation in the visible timeline.
wave zoom full

puts "Argmax simulation completed. Review Transcript for PASS messages."
