
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx is

    generic (
        G_CLKS_PER_BIT : positive := 434
    );

    port (

        -- System clock and reset
        clk       : in std_logic;
        rst_n     : in std_logic;

        -- UART serial input
        uart_rx_i : in std_logic;

        -- Byte output interface
        rx_data_o  : out std_logic_vector(7 downto 0);
        rx_valid_o : out std_logic;
        rx_ready_i : in  std_logic

    );

end entity uart_rx;


architecture rtl of uart_rx is

    ----------------------------------------------------------------
    -- UART RX STATE MACHINE
    ----------------------------------------------------------------
    type state_t is (
        S_IDLE,
        S_START,
        S_DATA,
        S_STOP,
        S_WAIT_READY
    );

    signal state : state_t := S_IDLE;


    ----------------------------------------------------------------
    -- UART INPUT SYNCHRONIZER
    ----------------------------------------------------------------
    signal rx_meta : std_logic := '1';
    signal rx_sync : std_logic := '1';


    ----------------------------------------------------------------
    -- UART RX REGISTERS
    ----------------------------------------------------------------
    signal clk_count : integer range 0 to G_CLKS_PER_BIT := 0;

    signal bit_index : integer range 0 to 7 := 0;

    signal shift_reg : std_logic_vector(7 downto 0) :=
        (others => '0');


    ----------------------------------------------------------------
    -- OUTPUT REGISTERS
    ----------------------------------------------------------------
    signal rx_data_reg : std_logic_vector(7 downto 0) :=
        (others => '0');

    signal rx_valid_reg : std_logic := '0';


begin

    ----------------------------------------------------------------
    -- 1. TWO-STAGE INPUT SYNCHRONIZER
    ----------------------------------------------------------------
    process(clk)

    begin

        if rising_edge(clk) then

            if rst_n = '0' then

                rx_meta <= '1';
                rx_sync <= '1';

            else

                rx_meta <= uart_rx_i;
                rx_sync <= rx_meta;

            end if;

        end if;

    end process;


    ----------------------------------------------------------------
    -- 2. UART RECEIVER FSM
    ----------------------------------------------------------------
    process(clk)

    begin

        if rising_edge(clk) then

            if rst_n = '0' then

                state <= S_IDLE;

                clk_count <= 0;

                bit_index <= 0;

                shift_reg <= (others => '0');

                rx_data_reg <= (others => '0');

                rx_valid_reg <= '0';


            else

                case state is


                    ------------------------------------------------
                    -- IDLE: WAIT FOR START BIT
                    ------------------------------------------------
                    when S_IDLE =>

                        rx_valid_reg <= '0';

                        if rx_sync = '0' then

                            clk_count <=
                                (G_CLKS_PER_BIT / 2) - 1;

                            state <= S_START;

                        end if;


                    ------------------------------------------------
                    -- START: VERIFY START BIT AT MIDPOINT
                    ------------------------------------------------
                    when S_START =>

                        if clk_count = 0 then

                            if rx_sync = '0' then

                                bit_index <= 0;

                                clk_count <= G_CLKS_PER_BIT - 1;

                                state <= S_DATA;

                            else

                                -- False start bit
                                state <= S_IDLE;

                            end if;

                        else

                            clk_count <= clk_count - 1;

                        end if;


                    ------------------------------------------------
                    -- DATA: RECEIVE 8 BITS, LSB FIRST
                    ------------------------------------------------
                    when S_DATA =>

                        if clk_count = 0 then

                            shift_reg <=
                                rx_sync & shift_reg(7 downto 1);

                            clk_count <= G_CLKS_PER_BIT - 1;


                            if bit_index = 7 then

                                state <= S_STOP;

                            else

                                bit_index <= bit_index + 1;

                            end if;

                        else

                            clk_count <= clk_count - 1;

                        end if;


                    ------------------------------------------------
                    -- STOP: CHECK STOP BIT
                    ------------------------------------------------
                    when S_STOP =>

                        if clk_count = 0 then

                            if rx_sync = '1' then

                                rx_data_reg <= shift_reg;

                                rx_valid_reg <= '1';

                                state <= S_WAIT_READY;

                            else

                                -- Invalid stop bit
                                rx_valid_reg <= '0';

                                state <= S_IDLE;

                            end if;

                        else

                            clk_count <= clk_count - 1;

                        end if;


                    ------------------------------------------------
                    -- WAIT: HOLD DATA UNTIL ACCEPTED
                    ------------------------------------------------
                    when S_WAIT_READY =>

                        if rx_ready_i = '1' then

                            rx_valid_reg <= '0';

                            state <= S_IDLE;

                        end if;


                end case;

            end if;

        end if;

    end process;


    ----------------------------------------------------------------
    -- 3. OUTPUT ASSIGNMENT
    ----------------------------------------------------------------
    rx_data_o  <= rx_data_reg;

    rx_valid_o <= rx_valid_reg;


end architecture rtl;
