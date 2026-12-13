
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package cnn_pkg is

    ----------------------------------------------------------------
    -- FPGA CONFIGURATION
    ----------------------------------------------------------------
    constant CLK_FREQ_HZ       : integer := 50000000;
    constant UART_BAUD_RATE   : integer := 115200;
    constant UART_CLKS_PER_BIT: integer :=
        CLK_FREQ_HZ / UART_BAUD_RATE;

    ----------------------------------------------------------------
    -- CNN INPUT
    ----------------------------------------------------------------
    constant IMG_WIDTH        : integer := 28;
    constant IMG_HEIGHT       : integer := 28;
    constant IMG_PIXELS       : integer :=
        IMG_WIDTH * IMG_HEIGHT;

    ----------------------------------------------------------------
    -- CONVOLUTION
    ----------------------------------------------------------------
    constant KERNEL_SIZE      : integer := 3;
    constant CONV_FILTERS     : integer := 4;

    constant CONV_WIDTH       : integer :=
        IMG_WIDTH - KERNEL_SIZE + 1;
    constant CONV_HEIGHT      : integer :=
        IMG_HEIGHT - KERNEL_SIZE + 1;

    constant CONV_KERNEL_ELEMS: integer :=
        KERNEL_SIZE * KERNEL_SIZE;

    constant CONV_POSITIONS   : integer :=
        CONV_WIDTH * CONV_HEIGHT;

    constant FMAP_DEPTH       : integer :=
        CONV_FILTERS * CONV_POSITIONS;

    ----------------------------------------------------------------
    -- MAX POOLING
    ----------------------------------------------------------------
    constant POOL_SIZE        : integer := 2;
    constant POOL_STRIDE      : integer := 2;

    constant POOL_WIDTH       : integer :=
        CONV_WIDTH / POOL_SIZE;
    constant POOL_HEIGHT      : integer :=
        CONV_HEIGHT / POOL_SIZE;

    constant POOL_PER_CHANNEL : integer :=
        POOL_WIDTH * POOL_HEIGHT;

    constant POOL_DEPTH       : integer :=
        CONV_FILTERS * POOL_PER_CHANNEL;

    ----------------------------------------------------------------
    -- FULLY CONNECTED
    ----------------------------------------------------------------
    constant FC_INPUTS        : integer := POOL_DEPTH;
    constant FC_CLASSES       : integer := 10;

    constant FC_WEIGHT_DEPTH  : integer :=
        FC_INPUTS * FC_CLASSES;

    ----------------------------------------------------------------
    -- DATA WIDTH
    ----------------------------------------------------------------
    constant PIXEL_WIDTH      : integer := 8;
    constant WEIGHT_WIDTH     : integer := 8;
    constant ACC_WIDTH        : integer := 32;
    constant FMAP_WIDTH       : integer := 32;
    constant POOL_DATA_WIDTH  : integer := 8;
    constant LOGIT_WIDTH      : integer := 32;

    ----------------------------------------------------------------
    -- MEMORY ADDRESS WIDTH
    ----------------------------------------------------------------
    constant IMG_ADDR_WIDTH  : integer := 10;
    constant CONV_W_ADDR_WIDTH: integer := 4;
    constant CONV_B_ADDR_WIDTH: integer := 2;
    constant FMAP_ADDR_WIDTH : integer := 12;
    constant POOL_ADDR_WIDTH : integer := 10;
    constant FC_W_ADDR_WIDTH : integer := 13;
    constant FC_B_ADDR_WIDTH : integer := 4;

    ----------------------------------------------------------------
    -- DATA TYPES
    ----------------------------------------------------------------
    subtype pixel_t is unsigned(PIXEL_WIDTH-1 downto 0);

    subtype weight_t is signed(WEIGHT_WIDTH-1 downto 0);

    subtype bias_t is signed(ACC_WIDTH-1 downto 0);

    subtype acc_t is signed(ACC_WIDTH-1 downto 0);

    subtype fmap_t is signed(FMAP_WIDTH-1 downto 0);

    subtype pool_t is unsigned(POOL_DATA_WIDTH-1 downto 0);

    subtype logit_t is signed(LOGIT_WIDTH-1 downto 0);

    ----------------------------------------------------------------
    -- MEMORY ADDRESS TYPES
    ----------------------------------------------------------------
    subtype img_addr_t is unsigned(IMG_ADDR_WIDTH-1 downto 0);

    subtype conv_weight_addr_t is
        unsigned(CONV_W_ADDR_WIDTH-1 downto 0);

    subtype conv_bias_addr_t is
        unsigned(CONV_B_ADDR_WIDTH-1 downto 0);

    subtype fmap_addr_t is
        unsigned(FMAP_ADDR_WIDTH-1 downto 0);

    subtype pool_addr_t is
        unsigned(POOL_ADDR_WIDTH-1 downto 0);

    subtype fc_weight_addr_t is
        unsigned(FC_W_ADDR_WIDTH-1 downto 0);

    subtype fc_bias_addr_t is
        unsigned(FC_B_ADDR_WIDTH-1 downto 0);

    ----------------------------------------------------------------
    -- ARRAY TYPES
    ----------------------------------------------------------------
    type pixel_array_t is array (natural range <>) of pixel_t;

    type weight_array_t is array (natural range <>) of weight_t;

    type acc_array_t is array (natural range <>) of acc_t;

    type fmap_array_t is array (natural range <>) of fmap_t;

    type pool_array_t is array (natural range <>) of pool_t;

end package cnn_pkg;
