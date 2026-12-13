
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity memory_subsystem is
    port (

        ------------------------------------------------------------
        -- SYSTEM CLOCK
        ------------------------------------------------------------
        clk : in std_logic;


        ------------------------------------------------------------
        -- IMG_RAM: IMAGE LOADER / CNN CONTROLLER
        ------------------------------------------------------------
        img_we      : in std_logic;
        img_wr_addr : in img_addr_t;
        img_data    : in pixel_t;

        img_re      : in std_logic;
        img_rd_addr : in img_addr_t;

        img_rd_data  : out pixel_t;
        img_rd_valid : out std_logic;


        ------------------------------------------------------------
        -- CONV_WEIGHT_ROM
        ------------------------------------------------------------
        conv_w_re   : in std_logic;
        conv_w_addr : in conv_weight_addr_t;

        conv_w_data  : out std_logic_vector(31 downto 0);
        conv_w_valid : out std_logic;


        ------------------------------------------------------------
        -- CONV_BIAS_ROM
        ------------------------------------------------------------
        conv_b_re   : in std_logic;
        conv_b_addr : in conv_bias_addr_t;

        conv_b_data  : out bias_t;
        conv_b_valid : out std_logic;


        ------------------------------------------------------------
        -- FMAP_RAM
        ------------------------------------------------------------
        fmap_we       : in std_logic;
        fmap_re       : in std_logic;
        fmap_addr     : in fmap_addr_t;
        fmap_wr_data  : in fmap_t;

        fmap_rd_data  : out fmap_t;
        fmap_rd_valid : out std_logic;


        ------------------------------------------------------------
        -- POOL_RAM
        ------------------------------------------------------------
        pool_we       : in std_logic;
        pool_re       : in std_logic;
        pool_addr     : in pool_addr_t;
        pool_wr_data  : in pool_t;

        pool_rd_data  : out pool_t;
        pool_rd_valid : out std_logic;


        ------------------------------------------------------------
        -- FC_WEIGHT_ROM
        ------------------------------------------------------------
        fc_w_re   : in std_logic;
        fc_w_addr : in fc_weight_addr_t;

        fc_w_data  : out weight_t;
        fc_w_valid : out std_logic;


        ------------------------------------------------------------
        -- FC_BIAS_ROM
        ------------------------------------------------------------
        fc_b_re   : in std_logic;
        fc_b_addr : in fc_bias_addr_t;

        fc_b_data  : out bias_t;
        fc_b_valid : out std_logic

    );

end entity memory_subsystem;


architecture structural of memory_subsystem is

begin

    ----------------------------------------------------------------
    -- 1. IMAGE RAM
    ----------------------------------------------------------------
    U_IMG_RAM: entity work.img_ram
        port map (

            clk          => clk,

            img_we       => img_we,
            img_wr_addr  => img_wr_addr,
            img_data     => img_data,

            img_re       => img_re,
            img_rd_addr  => img_rd_addr,

            img_rd_data  => img_rd_data,
            img_rd_valid => img_rd_valid

        );


    ----------------------------------------------------------------
    -- 2. CONVOLUTION WEIGHT ROM
    ----------------------------------------------------------------
    U_CONV_WEIGHT_ROM: entity work.conv_weight_rom
        port map (

            clk          => clk,

            conv_w_re    => conv_w_re,
            conv_w_addr  => conv_w_addr,

            conv_w_data  => conv_w_data,
            conv_w_valid => conv_w_valid

        );


    ----------------------------------------------------------------
    -- 3. CONVOLUTION BIAS ROM
    ----------------------------------------------------------------
    U_CONV_BIAS_ROM: entity work.conv_bias_rom
        port map (

            clk          => clk,

            conv_b_re    => conv_b_re,
            conv_b_addr  => conv_b_addr,

            conv_b_data  => conv_b_data,
            conv_b_valid => conv_b_valid

        );


    ----------------------------------------------------------------
    -- 4. FEATURE MAP RAM
    ----------------------------------------------------------------
    U_FMAP_RAM: entity work.fmap_ram
        port map (

            clk           => clk,

            fmap_we       => fmap_we,
            fmap_re       => fmap_re,

            fmap_addr     => fmap_addr,

            fmap_wr_data  => fmap_wr_data,

            fmap_rd_data  => fmap_rd_data,
            fmap_rd_valid => fmap_rd_valid

        );


    ----------------------------------------------------------------
    -- 5. POOL RAM
    ----------------------------------------------------------------
    U_POOL_RAM: entity work.pool_ram
        port map (

            clk           => clk,

            pool_we       => pool_we,
            pool_re       => pool_re,

            pool_addr     => pool_addr,

            pool_wr_data  => pool_wr_data,

            pool_rd_data  => pool_rd_data,
            pool_rd_valid => pool_rd_valid

        );


    ----------------------------------------------------------------
    -- 6. FULLY CONNECTED WEIGHT ROM
    ----------------------------------------------------------------
    U_FC_WEIGHT_ROM: entity work.fc_weight_rom
        port map (

            clk          => clk,

            fc_w_re      => fc_w_re,
            fc_w_addr    => fc_w_addr,

            fc_w_data    => fc_w_data,
            fc_w_valid   => fc_w_valid

        );


    ----------------------------------------------------------------
    -- 7. FULLY CONNECTED BIAS ROM
    ----------------------------------------------------------------
    U_FC_BIAS_ROM: entity work.fc_bias_rom
        port map (

            clk          => clk,

            fc_b_re      => fc_b_re,
            fc_b_addr    => fc_b_addr,

            fc_b_data    => fc_b_data,
            fc_b_valid   => fc_b_valid

        );


end architecture structural;
