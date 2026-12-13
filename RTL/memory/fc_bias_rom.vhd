
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity fc_bias_rom is
    port (

        -- System clock
        clk : in std_logic;

        -- ROM read interface
        fc_b_re   : in std_logic;
        fc_b_addr : in fc_bias_addr_t;

        -- ROM output
        fc_b_data  : out bias_t;
        fc_b_valid : out std_logic

    );
end entity fc_bias_rom;


architecture rtl of fc_bias_rom is

    ----------------------------------------------------------------
    -- MEGAWIZARD ROM INTERFACE
    ----------------------------------------------------------------
    signal ip_q : std_logic_vector(31 downto 0);

    signal ip_clken : std_logic;

    signal address_valid : std_logic;


    ----------------------------------------------------------------
    -- READ CONTROL REGISTERS
    ----------------------------------------------------------------
    signal rd_valid_reg : std_logic := '0';

    signal invalid_read_reg : std_logic := '1';


begin

    ----------------------------------------------------------------
    -- ADDRESS VALIDATION
    -- Valid address: 0 to 9
    ----------------------------------------------------------------
    address_valid <= '1'
        when to_integer(fc_b_addr) < FC_CLASSES
        else '0';


    ----------------------------------------------------------------
    -- ROM CLOCK ENABLE
    ----------------------------------------------------------------
    ip_clken <= fc_b_re and address_valid;


    ----------------------------------------------------------------
    -- FC BIAS ROM MEGAFUNCTION
    ----------------------------------------------------------------
    U_FC_BIAS_ROM_IP: entity work.fc_bias_rom_ip

        port map (

            address => std_logic_vector(fc_b_addr),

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


            --------------------------------------------------------
            -- READ OPERATION
            --------------------------------------------------------
            if fc_b_re = '1' then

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
    fc_b_data <=
        (others => '0') when invalid_read_reg = '1'
        else signed(ip_q);

    fc_b_valid <= rd_valid_reg;


end architecture rtl;
