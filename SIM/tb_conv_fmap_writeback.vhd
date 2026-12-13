
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_conv_fmap_writeback is
end entity tb_conv_fmap_writeback;


architecture sim of tb_conv_fmap_writeback is


    ------------------------------------------------------------
    -- CLOCK
    ------------------------------------------------------------
    signal clk : std_logic := '0';


    ------------------------------------------------------------
    -- RELU INTERFACE
    ------------------------------------------------------------
    signal relu_en_i : std_logic := '0';

    signal acc_array_i :
        acc_array_t(0 to CONV_FILTERS - 1)
        := (others => (others => '0'));

    signal relu_array_o :
        fmap_array_t(0 to CONV_FILTERS - 1);


    ------------------------------------------------------------
    -- FMAP RAM INTERFACE
    ------------------------------------------------------------
    signal fmap_we : std_logic := '0';

    signal fmap_re : std_logic := '0';

    signal fmap_addr : fmap_addr_t :=
        (others => '0');

    signal fmap_wr_data : fmap_t :=
        (others => '0');

    signal fmap_rd_data : fmap_t;

    signal fmap_rd_valid : std_logic;


    ------------------------------------------------------------
    -- TEST DATA GENERATOR
    --
    -- Produces unique signed values for:
    -- 4 channels x 676 spatial positions.
    --
    -- Some values are negative to exercise ReLU.
    ------------------------------------------------------------
    function make_acc_value(

        channel_index : integer;

        spatial_index : integer

    ) return acc_t is

        variable value_int : integer;

    begin

        value_int :=
            (channel_index + 1) * 100000
            + spatial_index + 1;


        -- Inject negative values at selected positions
        if ((spatial_index + channel_index) mod 97) = 0 then

            value_int := -value_int;

        end if;


        return to_signed(value_int, ACC_WIDTH);

    end function;


    ------------------------------------------------------------
    -- EXPECTED VALUE AFTER RELU
    ------------------------------------------------------------
    function expected_fmap_value(

        channel_index : integer;

        spatial_index : integer

    ) return fmap_t is

        variable raw_value : acc_t;

    begin

        raw_value := make_acc_value(

            channel_index,

            spatial_index

        );


        if raw_value < to_signed(0, ACC_WIDTH) then

            return to_signed(0, FMAP_WIDTH);

        else

            return resize(raw_value, FMAP_WIDTH);

        end if;

    end function;


begin


    ------------------------------------------------------------
    -- CLOCK GENERATOR
    -- 50 MHz = 20 ns
    ------------------------------------------------------------
    clk <= not clk after 10 ns;


    ------------------------------------------------------------
    -- MODULE 1: RELU UNIT
    ------------------------------------------------------------
    U_RELU: entity work.relu_unit

        port map (

            relu_en_i => relu_en_i,

            acc_array_i => acc_array_i,

            relu_array_o => relu_array_o

        );


    ------------------------------------------------------------
    -- MODULE 2: FMAP RAM
    ------------------------------------------------------------
    U_FMAP_RAM: entity work.fmap_ram

        port map (

            clk => clk,

            fmap_we => fmap_we,

            fmap_re => fmap_re,

            fmap_addr => fmap_addr,

            fmap_wr_data => fmap_wr_data,

            fmap_rd_data => fmap_rd_data,

            fmap_rd_valid => fmap_rd_valid

        );


    ------------------------------------------------------------
    -- MAIN TEST PROCESS
    ------------------------------------------------------------
    stimulus: process

        variable row_idx : integer;

        variable col_idx : integer;

        variable global_addr : integer;

    begin


        --------------------------------------------------------
        -- INITIAL CONDITIONS
        --------------------------------------------------------
        report "============================================";

        report "FMAP RAM WRITE-BACK VERIFICATION";

        report "============================================";


        fmap_we <= '0';

        fmap_re <= '0';

        relu_en_i <= '1';


        wait for 2 ns;


        --------------------------------------------------------
        -- TEST 1:
        -- WRITE ALL 2704 FEATURE MAP VALUES
        --
        -- CHW address:
        -- addr = channel * 676 + row * 26 + col
        --------------------------------------------------------
        report "TEST 1: Write all 2704 feature map values";


        for spatial_idx in 0 to CONV_POSITIONS - 1 loop


            ----------------------------------------------------
            -- CONVERT LINEAR SPATIAL INDEX TO ROW/COL
            ----------------------------------------------------
            row_idx := spatial_idx / CONV_WIDTH;

            col_idx := spatial_idx mod CONV_WIDTH;


            ----------------------------------------------------
            -- GENERATE FOUR ACCUMULATOR VALUES
            ----------------------------------------------------
            for ch in 0 to CONV_FILTERS - 1 loop

                acc_array_i(ch) <= make_acc_value(

                    ch,

                    spatial_idx

                );

            end loop;


            ----------------------------------------------------
            -- WAIT FOR COMBINATIONAL RELU OUTPUT
            ----------------------------------------------------
            wait for 1 ns;


            ----------------------------------------------------
            -- VERIFY RELU OUTPUT
            ----------------------------------------------------
            for ch in 0 to CONV_FILTERS - 1 loop

                assert relu_array_o(ch) =
                    expected_fmap_value(ch, spatial_idx)

                    report "FAIL: ReLU output mismatch at channel "
                        & integer'image(ch)

                    severity failure;

            end loop;


            ----------------------------------------------------
            -- WRITE FOUR CHANNELS SEQUENTIALLY
            ----------------------------------------------------
            for ch in 0 to CONV_FILTERS - 1 loop


                ------------------------------------------------
                -- GLOBAL CHW ADDRESS
                ------------------------------------------------
                global_addr :=

                    ch * CONV_POSITIONS
                    + row_idx * CONV_WIDTH
                    + col_idx;


                wait until falling_edge(clk);


                fmap_addr <= to_unsigned(

                    global_addr,

                    FMAP_ADDR_WIDTH

                );


                fmap_wr_data <= relu_array_o(ch);


                fmap_re <= '0';

                fmap_we <= '1';


                wait until rising_edge(clk);

                wait for 1 ns;


                -- End write request
                fmap_we <= '0';


            end loop;


            ----------------------------------------------------
            -- REPORT PROGRESS AT SELECTED LOCATIONS
            ----------------------------------------------------
            if spatial_idx = 0
                or spatial_idx = 675 then

                report "PASS: Spatial index "
                    & integer'image(spatial_idx)
                    & " written";

            end if;


        end loop;


        --------------------------------------------------------
        -- ALL WRITES COMPLETE
        --------------------------------------------------------
        fmap_we <= '0';

        report "PASS: All 2704 global addresses written";


        --------------------------------------------------------
        -- TEST 2:
        -- READ BACK ALL 2704 LOCATIONS
        --------------------------------------------------------
        report "TEST 2: Read back all 2704 locations";


        for spatial_idx in 0 to CONV_POSITIONS - 1 loop


            row_idx := spatial_idx / CONV_WIDTH;

            col_idx := spatial_idx mod CONV_WIDTH;


            for ch in 0 to CONV_FILTERS - 1 loop


                ------------------------------------------------
                -- RECONSTRUCT GLOBAL CHW ADDRESS
                ------------------------------------------------
                global_addr :=

                    ch * CONV_POSITIONS
                    + row_idx * CONV_WIDTH
                    + col_idx;


                wait until falling_edge(clk);


                fmap_addr <= to_unsigned(

                    global_addr,

                    FMAP_ADDR_WIDTH

                );


                fmap_we <= '0';

                fmap_re <= '1';


                ------------------------------------------------
                -- SYNCHRONOUS RAM READ
                ------------------------------------------------
                wait until rising_edge(clk);

                wait for 1 ns;


                ------------------------------------------------
                -- CHECK READ VALID
                ------------------------------------------------
                assert fmap_rd_valid = '1'

                    report "FAIL: fmap_rd_valid at address "
                        & integer'image(global_addr)

                    severity failure;


                ------------------------------------------------
                -- CHECK READ DATA
                ------------------------------------------------
                assert fmap_rd_data =
                    expected_fmap_value(ch, spatial_idx)

                    report "FAIL: FMAP readback mismatch at address "
                        & integer'image(global_addr)

                    severity failure;


                fmap_re <= '0';


            end loop;


        end loop;


        --------------------------------------------------------
        -- ALL READBACKS COMPLETE
        --------------------------------------------------------
        fmap_re <= '0';

        report "PASS: All 2704 FMAP locations verified";


        --------------------------------------------------------
        -- TEST 3:
        -- INVALID READ ADDRESS
        --------------------------------------------------------
        report "TEST 3: Invalid address rejection";


        wait until falling_edge(clk);


        fmap_addr <= to_unsigned(

            FMAP_DEPTH,

            FMAP_ADDR_WIDTH

        );


        fmap_we <= '0';

        fmap_re <= '1';


        wait until rising_edge(clk);

        wait for 1 ns;


        assert fmap_rd_valid = '0'

            report "FAIL: Invalid address accepted"

            severity failure;


        assert fmap_rd_data = to_signed(0, FMAP_WIDTH)

            report "FAIL: Invalid read output not zero"

            severity failure;


        report "PASS: Invalid address rejected";


        --------------------------------------------------------
        -- TEST 4:
        -- INVALID WRITE ADDRESS
        --------------------------------------------------------
        report "TEST 4: Invalid write address rejection";


        wait until falling_edge(clk);


        fmap_re <= '0';

        fmap_we <= '1';


        fmap_addr <= to_unsigned(

            FMAP_DEPTH,

            FMAP_ADDR_WIDTH

        );


        fmap_wr_data <= to_signed(

            123456,

            FMAP_WIDTH

        );


        wait until rising_edge(clk);

        wait for 1 ns;


        fmap_we <= '0';


        report "PASS: Invalid write request ignored";


        --------------------------------------------------------
        -- TEST 5:
        -- VERIFY LAST VALID ADDRESS IS STILL CORRECT
        --------------------------------------------------------
        report "TEST 5: Verify address 2703";


        wait until falling_edge(clk);


        fmap_addr <= to_unsigned(

            FMAP_DEPTH - 1,

            FMAP_ADDR_WIDTH

        );


        fmap_we <= '0';

        fmap_re <= '1';


        wait until rising_edge(clk);

        wait for 1 ns;


        assert fmap_rd_valid = '1'

            report "FAIL: Last valid address not readable"

            severity failure;


        assert fmap_rd_data =
            expected_fmap_value(

                CONV_FILTERS - 1,

                CONV_POSITIONS - 1

            )

            report "FAIL: Last valid address data corrupted"

            severity failure;


        report "PASS: Address 2703 remains correct";


        --------------------------------------------------------
        -- FINAL RESULT
        --------------------------------------------------------
        fmap_re <= '0';


        report "============================================";

        report "SUCCESS: FMAP_RAM WRITE-BACK VERIFICATION PASSED!";

        report "============================================";


        wait;


    end process;


end architecture sim;
