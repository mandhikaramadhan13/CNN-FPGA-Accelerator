# ============================================================
# CNN Accelerator - DE1 Cyclone II
# Clock: 50 MHz
# ============================================================

# ------------------------------------------------------------
# 1. Main clock
# ------------------------------------------------------------

create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]

derive_clock_uncertainty


# ------------------------------------------------------------
# 2. Asynchronous reset input
# KEY[3] asynchronously asserts reset synchronizer.
# ------------------------------------------------------------

set_false_path -from [get_ports {KEY[3]}]


# ------------------------------------------------------------
# 3. Asynchronous start button
# Exception only to first synchronizer stage.
# Path between synchronizer stages remains timed.
# ------------------------------------------------------------

set_false_path \
    -from [get_ports {KEY[1]}] \
    -to [get_registers {key1_meta}]


# ------------------------------------------------------------
# 4. UART asynchronous serial input
# Exception only to first synchronizer stage.
# Path between synchronizer stages remains timed.
# ------------------------------------------------------------

set_false_path \
    -from [get_ports {UART_RXD}] \
    -to [get_registers {*|rx_meta}]


# ------------------------------------------------------------
# 5. External visual outputs
# LEDs and seven-segment displays are not synchronous
# data-capture interfaces.
# ------------------------------------------------------------

set_false_path -to [get_ports {LEDR[0]}]
set_false_path -to [get_ports {LEDR[1]}]
set_false_path -to [get_ports {LEDR[2]}]
set_false_path -to [get_ports {LEDR[3]}]

set_false_path -to [get_ports {HEX0[0]}]
set_false_path -to [get_ports {HEX0[1]}]
set_false_path -to [get_ports {HEX0[2]}]
set_false_path -to [get_ports {HEX0[3]}]
set_false_path -to [get_ports {HEX0[4]}]
set_false_path -to [get_ports {HEX0[5]}]
set_false_path -to [get_ports {HEX0[6]}]