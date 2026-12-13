
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use ieee.std_logic_textio.all;
use std.textio.all;

use work.cnn_pkg.all;


entity tb_fc_weight_rom is
end entity tb_fc_weight_rom;


architecture sim of tb_fc_weight_rom is

    ----------------------------------------------------------------
    -- CLOCK
    ----------------------------------------------------------------
    signal clk : std_logic := '0';


    ----------------------------------------------------------------
    -- TEST CONTROL
    ----------------------------------------------------------------
    signal test_phase : integer := 0;

    signal class_index : integer := 0;

    signal input_index : integer := 0;


    ----------------------------------------------------------------
    -- ROM INPUT
    ----------------------------------------------------------------
    signal fc_w_re : std_logic := '0';

    signal fc_w_addr : fc_weight_addr_t :=
        (others => '0');


    ----------------------------------------------------------------
    -- ROM OUTPUT
    ----------------------------------------------------------------
    signal fc_w_data : weight_t;

    signal fc_w_valid : std_logic;


begin

    ----------------------------------------------------------------
    -- CLOCK GENERATION: 50 MHz
    ----------------------------------------------------------------
    clk <= not clk after 10 ns;


    ----------------------------------------------------------------
    -- DEVICE UNDER TEST
    ----------------------------------------------------------------
    DUT: entity work.fc_weight_rom

        port map (

            clk          => clk,

            fc_w_re      => fc_w_re,
            fc_w_addr    => fc_w_addr,

            fc_w_data    => fc_w_data,
            fc_w_valid   => fc_w_valid

        );


    ----------------------------------------------------------------
    -- TEST PROCESS
    ----------------------------------------------------------------
    stim_proc: process

        file expected_file : text open read_mode is
            "../MEM_INIT/fc_weight_rom.hex";

        variable line_buffer : line;

        variable expected_data :
            std_logic_vector(7 downto 0);


        procedure clock_tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;


    begin

        ------------------------------------------------------------
        -- WAIT FOR ROM INITIALIZATION
        ------------------------------------------------------------
        wait for 1 ns;


        ------------------------------------------------------------
        -- TEST 1: EXHAUSTIVE READ OF ALL 6760 WEIGHTS
        ------------------------------------------------------------
        fc_w_re <= '1';


        for i in 0 to FC_WEIGHT_DEPTH - 1 loop

            -- Class index: 0 to 9
            class_index <= i / FC_INPUTS;

            -- Input feature index: 0 to 675
            input_index <= i mod FC_INPUTS;

            -- Test phase: 1 to 10
            test_phase <= (i / FC_INPUTS) + 1;


            -- Apply ROM address
            fc_w_addr <= to_unsigned(
                i,
                FC_W_ADDR_WIDTH
            );


            --------------------------------------------------------
            -- READ EXPECTED DATA FROM HEX FILE
            --------------------------------------------------------
            assert not endfile(expected_file)

                report "FAIL: Expected HEX file ended prematurely"

                severity failure;


            readline(expected_file, line_buffer);

            hread(line_buffer, expected_data);


            --------------------------------------------------------
            -- WAIT FOR ROM READ
            --------------------------------------------------------
            clock_tick;


            --------------------------------------------------------
            -- CHECK READ VALID
            --------------------------------------------------------
            assert fc_w_valid = '1'

                report "FAIL: FC ROM invalid at address "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK SIGNED INT8 RAW DATA
            --------------------------------------------------------
            assert std_logic_vector(fc_w_data) = expected_data

                report "FAIL: FC weight mismatch at address "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- REPORT EACH CLASS BOUNDARY
            --------------------------------------------------------
            if (i mod FC_INPUTS) = 0 then

                report "PASS: FC class "
                    & integer'image(i / FC_INPUTS)
                    & " first weight matched"

                    severity note;

            end if;


            if (i mod FC_INPUTS) = FC_INPUTS - 1 then

                report "PASS: FC class "
                    & integer'image(i / FC_INPUTS)
                    & " all 676 weights matched"

                    severity note;

            end if;

        end loop;


        ------------------------------------------------------------
        -- CHECK HEX FILE LENGTH
        ------------------------------------------------------------
        assert endfile(expected_file)

            report "FAIL: HEX file contains extra data"

            severity failure;


        file_close(expected_file);


        ------------------------------------------------------------
        -- TEST 2: READ ENABLE DISABLED
        ------------------------------------------------------------
        test_phase <= 11;

        fc_w_re <= '0';

        clock_tick;


        assert fc_w_valid = '0'

            report "FAIL: FC ROM valid should be zero"

            severity failure;


        assert std_logic_vector(fc_w_data) = expected_data

            report "FAIL: FC ROM output should hold previous data"

            severity failure;


        report "PASS: FC ROM read disabled"

            severity note;


        ------------------------------------------------------------
        -- TEST 3: INVALID ADDRESS 6760
        ------------------------------------------------------------
        test_phase <= 12;

        fc_w_re <= '1';

        fc_w_addr <= to_unsigned(
            6760,
            FC_W_ADDR_WIDTH
        );

        clock_tick;


        assert fc_w_valid = '0'

            report "FAIL: Invalid address 6760 should not be valid"

            severity failure;


        assert fc_w_data = to_signed(0, WEIGHT_WIDTH)

            report "FAIL: Invalid address 6760 should return zero"

            severity failure;


        report "PASS: Invalid address 6760 rejected"

            severity note;


        ------------------------------------------------------------
        -- TEST 4: INVALID ADDRESS 8191
        ------------------------------------------------------------
        test_phase <= 13;

        fc_w_addr <= to_unsigned(
            8191,
            FC_W_ADDR_WIDTH
        );

        clock_tick;


        assert fc_w_valid = '0'

            report "FAIL: Invalid address 8191 should not be valid"

            severity failure;


        assert fc_w_data = to_signed(0, WEIGHT_WIDTH)

            report "FAIL: Invalid address 8191 should return zero"

            severity failure;


        report "PASS: Invalid address 8191 rejected"

            severity note;


        ------------------------------------------------------------
        -- TEST COMPLETED
        ------------------------------------------------------------
        test_phase <= 14;

        fc_w_re <= '0';


        report "SUCCESS: FC_WEIGHT_ROM verification passed!"

            severity note;


        wait;

    end process;

end architecture sim;
