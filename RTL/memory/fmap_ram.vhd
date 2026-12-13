
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity fmap_ram is
    port (

        -- System clock
        clk : in std_logic;

        -- Memory control
        fmap_we : in std_logic;
        fmap_re : in std_logic;

        -- Global address
        fmap_addr : in fmap_addr_t;

        -- Write data
        fmap_wr_data : in fmap_t;

        -- Read output
        fmap_rd_data  : out fmap_t;
        fmap_rd_valid : out std_logic

    );
end entity fmap_ram;


architecture rtl of fmap_ram is

    ----------------------------------------------------------------
    -- MEGAWIZARD RAM INTERFACE
    ----------------------------------------------------------------
    signal ram_q : std_logic_vector(31 downto 0);

    signal ram_clken : std_logic;
    signal ram_wren  : std_logic;

    signal address_valid : std_logic;


    ----------------------------------------------------------------
    -- READ CONTROL REGISTER
    ----------------------------------------------------------------
    signal rd_valid_reg : std_logic := '0';

    signal invalid_read_reg : std_logic := '0';


begin

    ----------------------------------------------------------------
    -- ADDRESS VALIDATION
    -- Valid global address: 0 to 2703
    ----------------------------------------------------------------
    address_valid <= '1'
        when to_integer(fmap_addr) < FMAP_DEPTH
        else '0';


    ----------------------------------------------------------------
    -- RAM ENABLE CONTROL
    ----------------------------------------------------------------
    ram_clken <=
        (fmap_we or fmap_re) and address_valid;

    ram_wren <=
        fmap_we and address_valid;


    ----------------------------------------------------------------
    -- FMAP RAM MEGAFUNCTION
    ----------------------------------------------------------------
    U_FMAP_RAM_IP: entity work.fmap_ram_ip

        port map (

            address => std_logic_vector(fmap_addr),

            clken => ram_clken,

            clock => clk,

            data => std_logic_vector(fmap_wr_data),

            wren => ram_wren,

            q => ram_q

        );


    ----------------------------------------------------------------
    -- READ VALID CONTROL
    ----------------------------------------------------------------
    process(clk)

    begin

        if rising_edge(clk) then

            -- Default: no valid read data
            rd_valid_reg <= '0';

            --------------------------------------------------------
            -- READ OPERATION
            --------------------------------------------------------
            if fmap_we = '0' and fmap_re = '1' then

                if address_valid = '1' then

                    rd_valid_reg <= '1';

                    invalid_read_reg <= '0';

                else

                    invalid_read_reg <= '1';

                end if;

            end if;

        end if;

    end process;

    ----------------------------------------------------------------
    -- OUTPUT ASSIGNMENT
    ----------------------------------------------------------------
    fmap_rd_data <=
        (others => '0') when invalid_read_reg = '1'
        else signed(ram_q);

    fmap_rd_valid <= rd_valid_reg;


end architecture rtl;
