
# ============================================================================
# Seven Segment Decoder Testbench
# Project: CNN Accelerator
# Simulator: Questa / ModelSim
#
# Run from Project_CNN_Accelerator root directory:
# do SIM/run_tb_sevenseg_decoder.do
# ============================================================================

transcript on

# Clean previous simulation
quit -sim

# Create work library if it does not exist
if {![file exists work]} {
    vlib work
}

vmap work work

# ============================================================================
# COMPILE
# ============================================================================

echo "========================================"
echo "COMPILING SEVEN SEGMENT DECODER"
echo "========================================"

vcom -2008 RTL/datapath/sevenseg_decoder.vhd

vcom -2008 SIM/tb_sevenseg_decoder.vhd

# ============================================================================
# LOAD SIMULATION
# ============================================================================

vsim -voptargs=+acc work.tb_sevenseg_decoder

# ============================================================================
# WAVE WINDOW
# ============================================================================

view wave

delete wave *

add wave -divider {SEVEN SEGMENT INPUTS}

add wave -radix binary sim:/tb_sevenseg_decoder/best_class_i

add wave -divider {HEX0 OUTPUT ACTIVE LOW}

add wave -radix binary sim:/tb_sevenseg_decoder/hex0_o

add wave -divider {TESTBENCH STATUS}

add wave -radix unsigned sim:/tb_sevenseg_decoder/test_step

add wave sim:/tb_sevenseg_decoder/tb_done

wave zoom full

# ============================================================================
# RUN SIMULATION
# ============================================================================
# Maximum execution time: 200 ns.
# Expected testbench completion: 161 ns.
# No run -all is used.

echo "========================================"
echo "RUNNING SEVEN SEGMENT TEST"
echo "========================================"

run 200 ns

wave zoom full

echo "========================================"
echo "SEVEN SEGMENT SIMULATION STOPPED"
echo "CHECK TRANSCRIPT FOR PASS RESULTS"
echo "========================================"
