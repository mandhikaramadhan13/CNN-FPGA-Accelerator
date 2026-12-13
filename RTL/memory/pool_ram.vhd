
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity pool_ram is
    port (

        -- System clock
        clk : in std_logic;

        -- Memory control
        pool_we : in std_logic;
        pool_re : in std_logic;

        -- Global address
        pool_addr : in pool_addr_t;

        -- Write data
        pool_wr_data : in pool_t;

        -- Read output
        pool_rd_data  : out pool_t;
        pool_rd_valid : out std_logic

    );
end entity pool_ram;


architecture rtl of pool_ram is

    ----------------------------------------------------------------
    -- MEGAWIZARD RAM INTERFACE
    ----------------------------------------------------------------
    signal ip_q : std_logic_vector(7 downto 0);

    signal ip_clken : std_logic;
    signal ip_wren  : std_logic;

    signal address_valid : std_logic;


    ----------------------------------------------------------------
    -- READ CONTROL REGISTERS
    ----------------------------------------------------------------
    signal rd_valid_reg : std_logic := '0';

    signal invalid_read_reg : std_logic := '0';


begin

    ----------------------------------------------------------------
    -- ADDRESS VALIDATION
    -- Valid global address: 0 to 675
    ----------------------------------------------------------------
    address_valid <= '1'
        when to_integer(pool_addr) < POOL_DEPTH
        else '0';


    ----------------------------------------------------------------
    -- RAM ENABLE CONTROL
    ----------------------------------------------------------------
    ip_clken <=
        (pool_we or pool_re) and address_valid;

    ip_wren <=
        pool_we and address_valid;


    ----------------------------------------------------------------
    -- POOL RAM MEGAFUNCTION
    ----------------------------------------------------------------
    U_POOL_RAM_IP: entity work.pool_ram_ip

        port map (

            address => std_logic_vector(pool_addr),

            clken => ip_clken,

            clock => clk,

            data => std_logic_vector(pool_wr_data),

            wren => ip_wren,

            q => ip_q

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
            -- READ OPERATION
            --------------------------------------------------------
            if pool_we = '0' and pool_re = '1' then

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
    pool_rd_data <=
        (others => '0') when invalid_read_reg = '1'
        else unsigned(ip_q);

    pool_rd_valid <= rd_valid_reg;


end architecture rtl;
