# ============================================================================
# Questa / ModelSim script: Final Stage 5 Datapath Integration Test
#
# Run this script from the Project_CNN_Accelerator ROOT directory:
#   do run_stage5_final_integration.do
#
# Prerequisites:
#   * The Altera/Intel simulation library 'altera_mf' is installed and mapped
#     in the Questa/ModelSim environment (same setup used for the prior FC
#     memory integration test).
#   * Actual MegaWizard VHDL IP files are present in QUARTUS_MEMORY_CHECKPOINT.
#   * Actual FC MIF files are present in MEM_INIT with their original names.
# ============================================================================

transcript on

# Avoid Tcl command substitution errors in divider labels: use braces.

# Verify that the script is run from the project root and all dependencies exist.
set required_files [list \
    "RTL/common/cnn_pkg.vhd" \
    "RTL/memory/pool_ram.vhd" \
    "RTL/memory/fc_weight_rom.vhd" \
    "RTL/memory/fc_bias_rom.vhd" \
    "RTL/datapath/mac_pe.vhd" \
    "RTL/datapath/conv_pe_array.vhd" \
    "RTL/datapath/argmax.vhd" \
    "RTL/datapath/sevenseg_decoder.vhd" \
    "QUARTUS_MEMORY_CHECKPOINT/pool_ram_ip.vhd" \
    "QUARTUS_MEMORY_CHECKPOINT/fc_weight_rom_ip.vhd" \
    "QUARTUS_MEMORY_CHECKPOINT/fc_bias_rom_ip.vhd" \
    "SIM/tb_stage5_final_integration.vhd" \
    "MEM_INIT/fc_weight_rom.mif" \
    "MEM_INIT/fc_bias_rom.mif" \
]

foreach f $required_files {
    if {![file exists $f]} {
        puts "ERROR: Required file not found: $f"
        puts "Run this script from the Project_CNN_Accelerator root folder."
        return
    }
}

# Stop a previous simulation, if present.
catch {quit -sim}

# Create/reuse the project's work library.
if {![file isdirectory "work"]} {
    vlib work
}
vmap work work

puts "============================================================"
puts "COMPILING STAGE 5 FINAL DATAPATH INTEGRATION"
puts "============================================================"

# 1. Shared package.
vcom -2008 -work work RTL/common/cnn_pkg.vhd

# 2. Actual MegaWizard IP entities (must precede their wrappers).
#    The IP entities reference Altera's 'altera_mf' simulation library.
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/pool_ram_ip.vhd
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/fc_weight_rom_ip.vhd
vcom -2008 -work work QUARTUS_MEMORY_CHECKPOINT/fc_bias_rom_ip.vhd

# 3. Actual memory wrappers.
vcom -2008 -work work RTL/memory/pool_ram.vhd
vcom -2008 -work work RTL/memory/fc_weight_rom.vhd
vcom -2008 -work work RTL/memory/fc_bias_rom.vhd

# 4. Shared physical PE bank and output modules.
vcom -2008 -work work RTL/datapath/mac_pe.vhd
vcom -2008 -work work RTL/datapath/conv_pe_array.vhd
vcom -2008 -work work RTL/datapath/argmax.vhd
vcom -2008 -work work RTL/datapath/sevenseg_decoder.vhd

# 5. Final integration testbench.
vcom -2008 -work work SIM/tb_stage5_final_integration.vhd

# Load with visibility for internal PE register and waveform tracing.
vsim -voptargs=+acc work.tb_stage5_final_integration

# Open Wave and add the important hardware-facing signals.
view wave
delete wave *

add wave -divider {Clock and reset}
add wave sim:/tb_stage5_final_integration/clk
add wave sim:/tb_stage5_final_integration/rst_n
add wave sim:/tb_stage5_final_integration/tb_done

add wave -divider {Test progress}
add wave -radix unsigned sim:/tb_stage5_final_integration/phase_trace
add wave -radix unsigned sim:/tb_stage5_final_integration/class_trace
add wave -radix unsigned sim:/tb_stage5_final_integration/feature_trace

add wave -divider {POOL_RAM actual IP wrapper}
add wave sim:/tb_stage5_final_integration/pool_we
add wave sim:/tb_stage5_final_integration/pool_re
add wave -radix unsigned sim:/tb_stage5_final_integration/pool_addr
add wave -radix unsigned sim:/tb_stage5_final_integration/pool_wr_data
add wave -radix unsigned sim:/tb_stage5_final_integration/pool_rd_data
add wave sim:/tb_stage5_final_integration/pool_rd_valid

add wave -divider {FC ROM actual IP wrappers}
add wave sim:/tb_stage5_final_integration/fc_b_re
add wave -radix unsigned sim:/tb_stage5_final_integration/fc_b_addr
add wave -radix signed sim:/tb_stage5_final_integration/fc_b_data
add wave sim:/tb_stage5_final_integration/fc_b_valid
add wave sim:/tb_stage5_final_integration/fc_w_re
add wave -radix unsigned sim:/tb_stage5_final_integration/fc_w_addr
add wave -radix signed sim:/tb_stage5_final_integration/fc_w_data
add wave sim:/tb_stage5_final_integration/fc_w_valid

add wave -divider {Shared four-PE bank / FC uses PE0}
add wave sim:/tb_stage5_final_integration/fc_mode_i
add wave sim:/tb_stage5_final_integration/clr_acc_i
add wave sim:/tb_stage5_final_integration/load_bias_i
add wave sim:/tb_stage5_final_integration/mac_en_i
add wave -radix unsigned sim:/tb_stage5_final_integration/feature_i
add wave -radix signed sim:/tb_stage5_final_integration/weight_i
add wave -radix signed sim:/tb_stage5_final_integration/bias_i
add wave -radix signed sim:/tb_stage5_final_integration/logit_o
add wave -radix signed sim:/tb_stage5_final_integration/pe_acc_array(0)
add wave -radix signed sim:/tb_stage5_final_integration/pe_acc_array(1)
add wave -radix signed sim:/tb_stage5_final_integration/pe_acc_array(2)
add wave -radix signed sim:/tb_stage5_final_integration/pe_acc_array(3)

add wave -divider {Argmax}
add wave sim:/tb_stage5_final_integration/argmax_init_i
add wave sim:/tb_stage5_final_integration/argmax_en_i
add wave -radix unsigned sim:/tb_stage5_final_integration/class_idx_i
add wave -radix signed sim:/tb_stage5_final_integration/max_logit_o
add wave -radix unsigned sim:/tb_stage5_final_integration/best_class_o

add wave -divider {DE1 HEX0 active-low output}
add wave -radix binary sim:/tb_stage5_final_integration/hex0_o

wave zoom full

puts "============================================================"
puts "RUNNING FINAL STAGE 5 DATAPATH INTEGRATION"
puts "Expected result: best_class=5, max_logit=122293, HEX0=0010010"
puts "FC mode activates shared PE0 only; PE1..PE3 are asserted to hold. Testbench stops clock after tb_done; watchdog limit is 200 us."
puts "============================================================"

# Natural completion is expected because the testbench stops its clock.
# The watchdog assertion catches a stuck test sequence after 200 us.
run -all

wave zoom full

puts "============================================================"
puts "SIMULATION RUN RETURNED. CHECK THE PASS SUMMARY ABOVE."
puts "Expected final signal values: tb_done=1, best_class_o=0101,"
puts "max_logit_o=122293, hex0_o=0010010."
puts "============================================================"
