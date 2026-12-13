
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity img_ram is
    port (

        -- System clock
        clk : in std_logic;

        -- Write interface
        img_we      : in std_logic;
        img_wr_addr : in img_addr_t;
        img_data    : in pixel_t;

        -- Read interface
        img_re      : in std_logic;
        img_rd_addr : in img_addr_t;

        -- Read output
        img_rd_data  : out pixel_t;
        img_rd_valid : out std_logic

    );
end entity img_ram;


architecture rtl of img_ram is

    ----------------------------------------------------------------
    -- MEGAWIZARD RAM INTERFACE
    ----------------------------------------------------------------
    signal ip_q : std_logic_vector(7 downto 0);

    signal ip_wren : std_logic;
    signal ip_rden : std_logic;


    ----------------------------------------------------------------
    -- ADDRESS VALIDATION
    ----------------------------------------------------------------
    signal wr_addr_valid : std_logic;
    signal rd_addr_valid : std_logic;


    ----------------------------------------------------------------
    -- READ CONTROL REGISTERS
    ----------------------------------------------------------------
    signal rd_valid_reg : std_logic := '0';

    signal invalid_read_reg : std_logic := '0';


begin

    ----------------------------------------------------------------
    -- WRITE ADDRESS VALIDATION
    -- Valid address: 0 to 783
    ----------------------------------------------------------------
    wr_addr_valid <= '1'
        when to_integer(img_wr_addr) < 784
        else '0';


    ----------------------------------------------------------------
    -- READ ADDRESS VALIDATION
    -- Valid address: 0 to 783
    ----------------------------------------------------------------
    rd_addr_valid <= '1'
        when to_integer(img_rd_addr) < 784
        else '0';


    ----------------------------------------------------------------
    -- WRITE ENABLE
    ----------------------------------------------------------------
    ip_wren <= img_we and wr_addr_valid;


    ----------------------------------------------------------------
    -- READ ENABLE
    ----------------------------------------------------------------
    ip_rden <= img_re and rd_addr_valid;


    ----------------------------------------------------------------
    -- IMG RAM MEGAFUNCTION
    ----------------------------------------------------------------
    U_IMG_RAM_IP: entity work.img_ram_ip

        port map (

            clock     => clk,

            data      => std_logic_vector(img_data),

            wraddress => std_logic_vector(img_wr_addr),

            wren      => ip_wren,

            rdaddress => std_logic_vector(img_rd_addr),

            rden      => ip_rden,

            q         => ip_q

        );


    ----------------------------------------------------------------
    -- READ VALID CONTROL
    ----------------------------------------------------------------
    process(clk)

    begin

        if rising_edge(clk) then

            -- Default: no valid read output
            rd_valid_reg <= '0';

            --------------------------------------------------------
            -- VALID READ REQUEST
            --------------------------------------------------------
            if img_re = '1' then

                if rd_addr_valid = '1' then

                    rd_valid_reg <= '1';

                    invalid_read_reg <= '0';

                ----------------------------------------------------
                -- INVALID READ ADDRESS
                ----------------------------------------------------
                else

                    invalid_read_reg <= '1';

                end if;

            end if;

        end if;

    end process;


    ----------------------------------------------------------------
    -- OUTPUT ASSIGNMENT
    ----------------------------------------------------------------
    img_rd_data <=
        (others => '0') when invalid_read_reg = '1'
        else unsigned(ip_q);

    img_rd_valid <= rd_valid_reg;


end architecture rtl;
