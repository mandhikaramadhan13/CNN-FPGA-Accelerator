# ============================================================================
# CNN Datapath Integration Testbench
# Run from the Project_CNN_Accelerator root directory:
#   do run_tb_cnn_datapath.do
# ============================================================================

transcript on

# Stop any previous simulation before creating a clean work library.
quit -sim
if {[file exists work]} {
    vdel -lib work -all
}
vlib work
vmap work work

puts "=================================================="
puts "COMPILE CNN DATAPATH INTEGRATION TEST"
puts "=================================================="

vcom -2008 RTL/common/cnn_pkg.vhd
vcom -2008 RTL/datapath/mac_pe.vhd
vcom -2008 RTL/datapath/conv_pe_array.vhd
vcom -2008 RTL/datapath/relu_unit.vhd
vcom -2008 RTL/datapath/maxpool_2x2.vhd
vcom -2008 RTL/datapath/requantizer.vhd
vcom -2008 RTL/datapath/argmax.vhd
vcom -2008 RTL/datapath/sevenseg_decoder.vhd
vcom -2008 RTL/datapath/cnn_datapath.vhd
vcom -2008 SIM/tb_cnn_datapath.vhd

puts "=================================================="
puts "START SIMULATION"
puts "=================================================="

vsim -voptargs=+acc work.tb_cnn_datapath
view wave

add wave -divider {CLOCK AND RESET}
add wave sim:/tb_cnn_datapath/clk
add wave sim:/tb_cnn_datapath/rst_n
add wave sim:/tb_cnn_datapath/tb_done

add wave -divider {CONV BIAS AND SHARED PE CONTROLS}
add wave sim:/tb_cnn_datapath/bias_load_en_i
add wave -radix unsigned sim:/tb_cnn_datapath/bias_idx_i
add wave sim:/tb_cnn_datapath/fc_mode_i
add wave sim:/tb_cnn_datapath/clr_acc_i
add wave sim:/tb_cnn_datapath/load_bias_i
add wave sim:/tb_cnn_datapath/mac_en_i

add wave -divider {CONV OPERANDS AND PE ACCUMULATORS}
add wave -radix unsigned sim:/tb_cnn_datapath/img_rd_data_i
add wave -radix hexadecimal sim:/tb_cnn_datapath/conv_w_data_i
add wave -radix decimal sim:/tb_cnn_datapath/pe_acc_array_o

add wave -divider {RELU AND FMAP WRITE DATA}
add wave sim:/tb_cnn_datapath/relu_en_i
add wave -radix unsigned sim:/tb_cnn_datapath/ch_sel_i
add wave -radix decimal sim:/tb_cnn_datapath/fmap_wr_data_o

add wave -divider {POOLING AND REQUANTIZATION}
add wave sim:/tb_cnn_datapath/pool_en_i
add wave sim:/tb_cnn_datapath/pool_first_i
add wave -radix decimal sim:/tb_cnn_datapath/fmap_rd_data_i
add wave -radix decimal sim:/tb_cnn_datapath/pool_max_o
add wave sim:/tb_cnn_datapath/requant_en_i
add wave -radix unsigned sim:/tb_cnn_datapath/pool_wr_data_o

add wave -divider {FC OPERANDS AND LOGIT}
add wave -radix unsigned sim:/tb_cnn_datapath/pool_rd_data_i
add wave -radix decimal sim:/tb_cnn_datapath/fc_w_data_i
add wave -radix decimal sim:/tb_cnn_datapath/fc_b_data_i
add wave -radix decimal sim:/tb_cnn_datapath/current_logit_o

add wave -divider {ARGMAX AND SEVEN SEGMENT}
add wave sim:/tb_cnn_datapath/argmax_init_i
add wave sim:/tb_cnn_datapath/argmax_en_i
add wave -radix unsigned sim:/tb_cnn_datapath/class_idx_i
add wave -radix binary sim:/tb_cnn_datapath/argmax_best_class_o
add wave -radix decimal sim:/tb_cnn_datapath/argmax_max_logit_o
add wave sim:/tb_cnn_datapath/out_latch_en_i
add wave -radix binary sim:/tb_cnn_datapath/display_class_o
add wave -radix binary sim:/tb_cnn_datapath/hex0_o

run 1 us
wave zoom full

puts "=================================================="
puts "SIMULATION WINDOW COMPLETE (1 us)"
puts "Check Transcript for: ALL CNN DATAPATH INTEGRATION TESTS PASSED"
puts "The testbench clock stops when tb_done becomes 1."
puts "=================================================="
