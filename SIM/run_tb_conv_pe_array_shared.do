# ============================================================================
# Questa / ModelSim script: shared four-PE CONV/FC reuse test
# Run from project root:
#   do run_tb_conv_pe_array_shared.do
# ============================================================================

transcript on
catch {quit -sim}

if {![file isdirectory "work"]} {
    vlib work
}
vmap work work

set required_files [list \
    "RTL/common/cnn_pkg.vhd" \
    "RTL/datapath/mac_pe.vhd" \
    "RTL/datapath/conv_pe_array.vhd" \
    "SIM/tb_conv_pe_array_shared.vhd" \
]
foreach f $required_files {
    if {![file exists $f]} {
        puts "ERROR: Required file not found: $f"
        puts "Run this script from the Project_CNN_Accelerator root directory."
        return
    }
}

puts "============================================================"
puts "COMPILE: SHARED MAC PE BANK"
puts "============================================================"
vcom -2008 -work work RTL/common/cnn_pkg.vhd
vcom -2008 -work work RTL/datapath/mac_pe.vhd
vcom -2008 -work work RTL/datapath/conv_pe_array.vhd
vcom -2008 -work work SIM/tb_conv_pe_array_shared.vhd

vsim -voptargs=+acc work.tb_conv_pe_array_shared
view wave
delete wave *

add wave -divider {CLOCK AND RESET}
add wave sim:/tb_conv_pe_array_shared/clk
add wave sim:/tb_conv_pe_array_shared/rst_n
add wave sim:/tb_conv_pe_array_shared/sim_done
add wave sim:/tb_conv_pe_array_shared/tb_done
add wave -radix unsigned sim:/tb_conv_pe_array_shared/test_step

add wave -divider {MODE AND SHARED CONTROL}
add wave sim:/tb_conv_pe_array_shared/fc_mode_i
add wave sim:/tb_conv_pe_array_shared/clr_acc_i
add wave sim:/tb_conv_pe_array_shared/load_bias_i
add wave sim:/tb_conv_pe_array_shared/mac_en_i

add wave -divider {CONV OPERANDS}
add wave -radix unsigned sim:/tb_conv_pe_array_shared/pixel_i
add wave -radix hexadecimal sim:/tb_conv_pe_array_shared/packed_weight_i
add wave -radix signed sim:/tb_conv_pe_array_shared/bias_array_i

add wave -divider {FC OPERANDS}
add wave -radix unsigned sim:/tb_conv_pe_array_shared/fc_feature_i
add wave -radix signed sim:/tb_conv_pe_array_shared/fc_weight_i
add wave -radix signed sim:/tb_conv_pe_array_shared/fc_bias_i

add wave -divider {FOUR PHYSICAL PE ACCUMULATORS}
add wave -radix signed sim:/tb_conv_pe_array_shared/acc_array_o(0)
add wave -radix signed sim:/tb_conv_pe_array_shared/acc_array_o(1)
add wave -radix signed sim:/tb_conv_pe_array_shared/acc_array_o(2)
add wave -radix signed sim:/tb_conv_pe_array_shared/acc_array_o(3)

add wave -divider {INTERNAL PE0 MUX}
add wave -radix unsigned sim:/tb_conv_pe_array_shared/DUT/pe_pixel_bus(0)
add wave -radix signed sim:/tb_conv_pe_array_shared/DUT/pe_weight_bus(0)
add wave -radix signed sim:/tb_conv_pe_array_shared/DUT/pe_bias_bus(0)

wave zoom full
puts "============================================================"
puts "RUNNING SHARED PE REUSE TEST"
puts "Expected CONV accumulators: 20, 5, 50, 15"
puts "Expected FC PE0 accumulator: 1006; PE1..PE3 hold"
puts "============================================================"
run -all
wave zoom full
puts "============================================================"
puts "SHARED PE TEST FINISHED - CHECK ALL PASS MESSAGES"
puts "============================================================"
