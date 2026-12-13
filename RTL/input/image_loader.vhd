
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity image_loader is
    port (
        clk   : in std_logic;
        rst_n : in std_logic;

        -- Byte stream from UART RX
        rx_data_i  : in std_logic_vector(7 downto 0);
        rx_valid_i : in std_logic;
        rx_ready_o : out std_logic;

        -- Top-level permission to accept an image byte
        accept_enable_i : in std_logic;

        -- IMG_RAM write interface
        img_we_o      : out std_logic;
        img_wr_addr_o : out img_addr_t;
        img_data_o    : out pixel_t;

        -- Image transaction status
        img_load_start_o : out std_logic;
        img_load_done_o  : out std_logic
    );
end entity image_loader;

architecture rtl of image_loader is
    signal img_we_reg : std_logic := '0';
    signal img_wr_addr_reg : img_addr_t := (others => '0');
    signal img_data_reg : pixel_t := (others => '0');

    signal img_load_start_reg : std_logic := '0';
    signal img_load_done_reg  : std_logic := '0';

    signal pixel_count : integer range 0 to IMG_PIXELS - 1 := 0;
begin
    -- UART is always drained when the system is out of reset. If the loader is
    -- disabled, received bytes are discarded by not asserting a memory write.
    rx_ready_o <= rst_n;

    process(clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                pixel_count <= 0;
                img_we_reg <= '0';
                img_wr_addr_reg <= (others => '0');
                img_data_reg <= (others => '0');
                img_load_start_reg <= '0';
                img_load_done_reg <= '0';
            else
                -- Default: all write/status signals are one-cycle pulses.
                img_we_reg <= '0';
                img_load_start_reg <= '0';
                img_load_done_reg <= '0';

                if rx_valid_i = '1' and accept_enable_i = '1' then
                    img_we_reg <= '1';
                    img_wr_addr_reg <= to_unsigned(pixel_count, IMG_ADDR_WIDTH);
                    img_data_reg <= unsigned(rx_data_i);

                    if pixel_count = 0 then
                        img_load_start_reg <= '1';
                    end if;

                    if pixel_count = IMG_PIXELS - 1 then
                        img_load_done_reg <= '1';
                        pixel_count <= 0;
                    else
                        pixel_count <= pixel_count + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

    img_we_o <= img_we_reg;
    img_wr_addr_o <= img_wr_addr_reg;
    img_data_o <= img_data_reg;
    img_load_start_o <= img_load_start_reg;
    img_load_done_o <= img_load_done_reg;
end architecture rtl;
