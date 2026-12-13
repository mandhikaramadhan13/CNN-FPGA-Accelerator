
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity fc_weight_rom is
    port (

        -- System clock
        clk : in std_logic;

        -- ROM read interface
        fc_w_re   : in std_logic;
        fc_w_addr : in fc_weight_addr_t;

        -- ROM output
        fc_w_data  : out weight_t;
        fc_w_valid : out std_logic

    );
end entity fc_weight_rom;


architecture rtl of fc_weight_rom is

    ----------------------------------------------------------------
    -- MEGAWIZARD ROM INTERFACE
    ----------------------------------------------------------------
    signal ip_q : std_logic_vector(7 downto 0);

    signal ip_clken : std_logic;

    signal address_valid : std_logic;


    ----------------------------------------------------------------
    -- READ CONTROL REGISTERS
    ----------------------------------------------------------------
    signal rd_valid_reg : std_logic := '0';

    signal invalid_read_reg : std_logic := '0';


begin

    ----------------------------------------------------------------
    -- ADDRESS VALIDATION
    -- Valid address: 0 to 6759
    ----------------------------------------------------------------
    address_valid <= '1'
        when to_integer(fc_w_addr) < FC_WEIGHT_DEPTH
        else '0';


    ----------------------------------------------------------------
    -- ROM CLOCK ENABLE
    ----------------------------------------------------------------
    ip_clken <= fc_w_re and address_valid;


    ----------------------------------------------------------------
    -- FC WEIGHT ROM MEGAFUNCTION
    ----------------------------------------------------------------
    U_FC_WEIGHT_ROM_IP: entity work.fc_weight_rom_ip

        port map (

            address => std_logic_vector(fc_w_addr),

            clken => ip_clken,

            clock => clk,

            q => ip_q

        );


    ----------------------------------------------------------------
    -- READ VALID CONTROL
    ----------------------------------------------------------------
    process(clk)

    begin

        if rising_edge(clk) then

            -- Default: no valid output
            rd_valid_reg <= '0';


            if fc_w_re = '1' then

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
    fc_w_data <=
        (others => '0') when invalid_read_reg = '1'
        else signed(ip_q);

    fc_w_valid <= rd_valid_reg;


end architecture rtl;
