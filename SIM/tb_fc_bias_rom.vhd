
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use ieee.std_logic_textio.all;
use std.textio.all;

use work.cnn_pkg.all;


entity tb_fc_bias_rom is
end entity tb_fc_bias_rom;


architecture sim of tb_fc_bias_rom is

    ----------------------------------------------------------------
    -- CLOCK
    ----------------------------------------------------------------
    signal clk : std_logic := '0';


    ----------------------------------------------------------------
    -- TEST CONTROL
    ----------------------------------------------------------------
    signal test_phase : integer := 0;

    signal class_index : integer := 0;


    ----------------------------------------------------------------
    -- ROM INPUT
    ----------------------------------------------------------------
    signal fc_b_re : std_logic := '0';

    signal fc_b_addr : fc_bias_addr_t :=
        (others => '0');


    ----------------------------------------------------------------
    -- ROM OUTPUT
    ----------------------------------------------------------------
    signal fc_b_data : bias_t;

    signal fc_b_valid : std_logic;


    ----------------------------------------------------------------
    -- EXPECTED HEX DATA
    ----------------------------------------------------------------
    type expected_hex_t is array (
        0 to FC_CLASSES - 1
    ) of std_logic_vector(31 downto 0);


    constant EXPECTED_HEX : expected_hex_t := (

        0 => x"FFFFFFCE",
        1 => x"000004FE",
        2 => x"000000F1",
        3 => x"FFFFFC62",
        4 => x"FFFFFEFD",
        5 => x"000004FC",
        6 => x"FFFFFEC2",
        7 => x"0000045B",
        8 => x"FFFFF881",
        9 => x"FFFFFD8F"

    );


    ----------------------------------------------------------------
    -- EXPECTED SIGNED BIAS VALUES
    ----------------------------------------------------------------
    type expected_bias_t is array (
        0 to FC_CLASSES - 1
    ) of integer;


    constant EXPECTED_BIAS : expected_bias_t := (

        0 => -50,
        1 => 1278,
        2 => 241,
        3 => -926,
        4 => -259,
        5 => 1276,
        6 => -318,
        7 => 1115,
        8 => -1919,
        9 => -625

    );


begin

    ----------------------------------------------------------------
    -- CLOCK GENERATION: 50 MHz
    ----------------------------------------------------------------
    clk <= not clk after 10 ns;


    ----------------------------------------------------------------
    -- DEVICE UNDER TEST
    ----------------------------------------------------------------
    DUT: entity work.fc_bias_rom

        port map (

            clk          => clk,

            fc_b_re      => fc_b_re,
            fc_b_addr    => fc_b_addr,

            fc_b_data    => fc_b_data,
            fc_b_valid   => fc_b_valid

        );


    ----------------------------------------------------------------
    -- TEST PROCESS
    ----------------------------------------------------------------
    stim_proc: process

        file expected_file : text open read_mode is
            "../MEM_INIT/fc_bias_rom.hex";

        variable line_buffer : line;

        variable expected_data :
            std_logic_vector(31 downto 0);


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
        -- TEST 1 TO 10: READ ALL CLASS BIASES
        ------------------------------------------------------------
        fc_b_re <= '1';


        for i in 0 to FC_CLASSES - 1 loop

            test_phase <= i + 1;

            class_index <= i;


            -- Apply ROM address
            fc_b_addr <= to_unsigned(
                i,
                FC_B_ADDR_WIDTH
            );


            --------------------------------------------------------
            -- READ EXPECTED DATA FROM HEX FILE
            --------------------------------------------------------
            assert not endfile(expected_file)

                report "FAIL: Expected bias HEX file ended early"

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
            assert fc_b_valid = '1'

                report "FAIL: FC bias ROM invalid at class "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK RAW 32-BIT HEX DATA
            --------------------------------------------------------
            assert std_logic_vector(fc_b_data) =
                EXPECTED_HEX(i)

                report "FAIL: FC bias HEX mismatch at class "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK DATA AGAINST HEX FILE
            --------------------------------------------------------
            assert std_logic_vector(fc_b_data) = expected_data

                report "FAIL: FC bias file mismatch at class "
                    & integer'image(i)

                severity failure;


            --------------------------------------------------------
            -- CHECK SIGNED INTEGER VALUE
            --------------------------------------------------------
            assert fc_b_data =
                to_signed(EXPECTED_BIAS(i), ACC_WIDTH)

                report "FAIL: FC signed bias mismatch at class "
                    & integer'image(i)

                severity failure;


            report "PASS: FC bias class "
                & integer'image(i)
                & " matched, signed value = "
                & integer'image(EXPECTED_BIAS(i))

                severity note;

        end loop;


        ------------------------------------------------------------
        -- CHECK HEX FILE LENGTH
        ------------------------------------------------------------
        assert endfile(expected_file)

            report "FAIL: FC bias HEX file contains extra data"

            severity failure;


        file_close(expected_file);


        ------------------------------------------------------------
        -- TEST 11: READ ENABLE DISABLED
        ------------------------------------------------------------
        test_phase <= 11;

        fc_b_re <= '0';

        clock_tick;


        assert fc_b_valid = '0'

            report "FAIL: FC bias ROM valid should be zero"

            severity failure;


        -- Output should hold last valid bias
        assert fc_b_data =
            to_signed(EXPECTED_BIAS(9), ACC_WIDTH)

            report "FAIL: FC bias output should hold previous data"

            severity failure;


        report "PASS: FC bias ROM read disabled"

            severity note;


        ------------------------------------------------------------
        -- TEST 12: INVALID ADDRESS 10
        ------------------------------------------------------------
        test_phase <= 12;

        fc_b_re <= '1';

        fc_b_addr <= to_unsigned(
            10,
            FC_B_ADDR_WIDTH
        );

        clock_tick;


        assert fc_b_valid = '0'

            report "FAIL: Invalid address 10 should not be valid"

            severity failure;


        assert fc_b_data = to_signed(0, ACC_WIDTH)

            report "FAIL: Invalid address 10 should return zero"

            severity failure;


        report "PASS: Invalid FC bias address 10 rejected"

            severity note;


        ------------------------------------------------------------
        -- TEST 13: INVALID ADDRESS 15
        ------------------------------------------------------------
        test_phase <= 13;

        fc_b_addr <= to_unsigned(
            15,
            FC_B_ADDR_WIDTH
        );

        clock_tick;


        assert fc_b_valid = '0'

            report "FAIL: Invalid address 15 should not be valid"

            severity failure;


        assert fc_b_data = to_signed(0, ACC_WIDTH)

            report "FAIL: Invalid address 15 should return zero"

            severity failure;


        report "PASS: Invalid FC bias address 15 rejected"

            severity note;


        ------------------------------------------------------------
        -- TEST COMPLETED
        ------------------------------------------------------------
        test_phase <= 14;

        fc_b_re <= '0';


        report "SUCCESS: FC_BIAS_ROM verification passed!"

            severity note;


        wait;

    end process;

end architecture sim;
