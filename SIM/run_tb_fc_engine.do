# Run from the CNN project root directory.
# This unit test does not instantiate MegaWizard IPs, so altera_mf is not needed.

if {![file exists work]} {
    vlib work
}

vcom -2008 RTL/common/cnn_pkg.vhd
vcom -2008 RTL/datapath/mac_pe.vhd
vcom -2008 RTL/datapath/fc_engine.vhd
vcom -2008 SIM/tb_fc_engine.vhd

vsim work.tb_fc_engine
add wave -r sim:/tb_fc_engine/*
run -all
