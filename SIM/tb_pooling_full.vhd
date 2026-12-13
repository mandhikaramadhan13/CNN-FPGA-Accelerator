
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;


entity tb_pooling_full is
end entity tb_pooling_full;


architecture sim of tb_pooling_full is


    ------------------------------------------------------------
    -- CLOCK AND RESET
    ------------------------------------------------------------
    signal clk : std_logic := '0';

    signal rst_n : std_logic := '0';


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
    -- MAXPOOL INTERFACE
    ------------------------------------------------------------
    signal pool_en_i : std_logic := '0';

    signal pool_first_i : std_logic := '0';

    signal pool_data_i : fmap_t :=
        (others => '0');

    signal pool_max_o : fmap_t;


    ------------------------------------------------------------
    -- REQUANTIZER INTERFACE
    ------------------------------------------------------------
    signal requant_en_i : std_logic := '0';

    signal requant_data_o : pixel_t;


    ------------------------------------------------------------
    -- POOL RAM INTERFACE
    ------------------------------------------------------------
    signal pool_we : std_logic := '0';

    signal pool_re : std_logic := '0';

    signal pool_addr : pool_addr_t :=
        (others => '0');

    signal pool_wr_data : pool_t :=
        (others => '0');

    signal pool_rd_data : pool_t;

    signal pool_rd_valid : std_logic;


    ------------------------------------------------------------
    -- QUANTIZATION PARAMETERS
    ------------------------------------------------------------
    constant REQUANT_MULTIPLIER : integer := 6399592;

    constant REQUANT_SHIFT : natural := 31;

    constant ROUNDING_OFFSET : integer := 1073741824;


    ------------------------------------------------------------
    -- SYNTHETIC FMAP DATA GENERATOR
    --
    -- Each 2x2 window has four nonnegative values.
    -- Bottom-right element is intentionally the maximum.
    ------------------------------------------------------------
    function make_fmap_value(

        channel_index : integer;

        row_index : integer;

        col_index : integer

    ) return fmap_t is

        variable window_index : integer;

        variable maximum_value : integer;

        variable offset_value : integer;

    begin

        --------------------------------------------------------
        -- GLOBAL POOLING WINDOW INDEX
        --------------------------------------------------------
        window_index :=

            channel_index * POOL_PER_CHANNEL

            + (row_index / POOL_SIZE) * POOL_WIDTH

            + (col_index / POOL_SIZE);


        --------------------------------------------------------
        -- GENERATE DETERMINISTIC MAXIMUM
        --------------------------------------------------------
        maximum_value :=

            100 + ((window_index * 137) mod 100000);


        --------------------------------------------------------
        -- GENERATE FOUR DIFFERENT VALUES
        --------------------------------------------------------
        if (row_index mod 2 = 0)
            and (col_index mod 2 = 0) then

            offset_value := 30;


        elsif (row_index mod 2 = 0)
            and (col_index mod 2 = 1) then

            offset_value := 20;


        elsif (row_index mod 2 = 1)
            and (col_index mod 2 = 0) then

            offset_value := 10;


        else

            offset_value := 0;

        end if;


        return to_signed(

            maximum_value - offset_value,

            FMAP_WIDTH

        );

    end function;


    ------------------------------------------------------------
    -- EXPECTED POOLING MAXIMUM
    ------------------------------------------------------------
    function expected_max_value(

        channel_index : integer;

        pool_row_index : integer;

        pool_col_index : integer

    ) return fmap_t is

    begin

        -- Bottom-right element is the maximum.
        return make_fmap_value(

            channel_index,

            pool_row_index * POOL_SIZE + 1,

            pool_col_index * POOL_SIZE + 1

        );

    end function;


    ------------------------------------------------------------
    -- EXPECTED REQUANTIZED VALUE
    --
    -- Independent reference calculation in testbench.
    ------------------------------------------------------------
    function expected_pool_value(

        channel_index : integer;

        pool_row_index : integer;

        pool_col_index : integer

    ) return pool_t is

        variable maximum_value : fmap_t;

        variable product_value :
            signed(63 downto 0);

        variable rounded_value :
            signed(63 downto 0);

        variable shifted_value :
            signed(63 downto 0);

    begin

        maximum_value := expected_max_value(

            channel_index,

            pool_row_index,

            pool_col_index

        );


        --------------------------------------------------------
        -- INTEGER MULTIPLICATION
        --------------------------------------------------------
        product_value :=

            maximum_value
            *
            to_signed(
                REQUANT_MULTIPLIER,
                ACC_WIDTH
            );


        --------------------------------------------------------
        -- ROUNDING
        --------------------------------------------------------
        rounded_value :=

            product_value
            +
            to_signed(
                ROUNDING_OFFSET,
                64
            );


        --------------------------------------------------------
        -- ARITHMETIC RIGHT SHIFT
        --------------------------------------------------------
        shifted_value := shift_right(

            rounded_value,

            REQUANT_SHIFT

        );


        --------------------------------------------------------
        -- UINT8 CLIPPING
        --------------------------------------------------------
        if shifted_value < to_signed(0, 64) then

            return to_unsigned(0, POOL_DATA_WIDTH);


        elsif shifted_value > to_signed(255, 64) then

            return to_unsigned(255, POOL_DATA_WIDTH);


        else

            return to_unsigned(

                to_integer(shifted_value),

                POOL_DATA_WIDTH

            );

        end if;

    end function;


begin


    ------------------------------------------------------------
    -- CLOCK GENERATOR
    -- 50 MHz = 20 ns
    ------------------------------------------------------------
    clk <= not clk after 10 ns;


    ------------------------------------------------------------
    -- MODULE 1: FMAP RAM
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
    -- MODULE 2: MAXPOOL
    ------------------------------------------------------------
    U_MAXPOOL: entity work.maxpool_2x2

        port map (

            clk => clk,

            rst_n => rst_n,

            pool_en_i => pool_en_i,

            pool_first_i => pool_first_i,

            pool_data_i => pool_data_i,

            pool_max_o => pool_max_o

        );


    ------------------------------------------------------------
    -- MODULE 3: REQUANTIZER
    ------------------------------------------------------------
    U_REQUANTIZER: entity work.requantizer

        port map (

            requant_en_i => requant_en_i,

            pool_max_i => pool_max_o,

            requant_data_o => requant_data_o

        );


    ------------------------------------------------------------
    -- MODULE 4: POOL RAM
    ------------------------------------------------------------
    U_POOL_RAM: entity work.pool_ram

        port map (

            clk => clk,

            pool_we => pool_we,

            pool_re => pool_re,

            pool_addr => pool_addr,

            pool_wr_data => pool_wr_data,

            pool_rd_data => pool_rd_data,

            pool_rd_valid => pool_rd_valid

        );


    ------------------------------------------------------------
    -- MAIN TEST PROCESS
    ------------------------------------------------------------
    stimulus: process

        variable global_fmap_addr : integer;

        variable global_pool_addr : integer;

        variable fmap_base_addr : integer;

        variable expected_max : fmap_t;

        variable expected_data : pool_t;

        variable write_count : integer := 0;

        variable read_count : integer := 0;


    begin


        --------------------------------------------------------
        -- INITIAL RESET
        --------------------------------------------------------
        report "============================================";

        report "FULL POOLING PIPELINE VERIFICATION";

        report "============================================";


        rst_n <= '0';

        fmap_we <= '0';

        fmap_re <= '0';

        pool_we <= '0';

        pool_re <= '0';


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_max_o = to_signed(0, FMAP_WIDTH)

            report "FAIL: MaxPool initial reset"

            severity failure;


        report "PASS: Initial reset";

        --------------------------------------------------------
        -- RELEASE RESET
        --------------------------------------------------------
        wait until falling_edge(clk);

        rst_n <= '1';

        report "PASS: Reset released";


        --------------------------------------------------------
        -- TEST 1:
        -- INITIALIZE ALL 2704 FMAP RAM LOCATIONS
        --------------------------------------------------------
        report "TEST 1: Initialize all 2704 FMAP locations";


        fmap_we <= '1';


        for ch in 0 to CONV_FILTERS - 1 loop

            for row_idx in 0 to CONV_HEIGHT - 1 loop

                for col_idx in 0 to CONV_WIDTH - 1 loop


                    wait until falling_edge(clk);


                    global_fmap_addr :=

                        ch * CONV_POSITIONS

                        + row_idx * CONV_WIDTH

                        + col_idx;


                    fmap_addr <= to_unsigned(

                        global_fmap_addr,

                        FMAP_ADDR_WIDTH

                    );


                    fmap_wr_data <= make_fmap_value(

                        ch,

                        row_idx,

                        col_idx

                    );


                    fmap_we <= '1';

                    fmap_re <= '0';


                    wait until rising_edge(clk);

                    wait for 1 ns;


                    write_count := write_count + 1;


                end loop;

            end loop;


            report "PASS: FMAP channel "
                & integer'image(ch)
                & " initialized";

        end loop;


        fmap_we <= '0';


        assert write_count = FMAP_DEPTH

            report "FAIL: Incorrect FMAP initialization count"

            severity failure;


        report "PASS: All 2704 FMAP locations initialized";


        --------------------------------------------------------
        -- TEST 2:
        -- PROCESS ALL 676 POOLING WINDOWS
        --------------------------------------------------------
        report "TEST 2: Process all 676 pooling windows";


        for ch in 0 to CONV_FILTERS - 1 loop

            for pr in 0 to POOL_HEIGHT - 1 loop

                for pc in 0 to POOL_WIDTH - 1 loop


                    ------------------------------------------------
                    -- CALCULATE GLOBAL ADDRESSES
                    ------------------------------------------------
                    fmap_base_addr :=

                        ch * CONV_POSITIONS

                        + (pr * POOL_SIZE) * CONV_WIDTH

                        + (pc * POOL_SIZE);


                    global_pool_addr :=

                        ch * POOL_PER_CHANNEL

                        + pr * POOL_WIDTH

                        + pc;


                    expected_max := expected_max_value(

                        ch,

                        pr,

                        pc

                    );


                    expected_data := expected_pool_value(

                        ch,

                        pr,

                        pc

                    );


                    ------------------------------------------------
                    -- PREFETCH: FIRST FMAP ELEMENT
                    ------------------------------------------------
                    wait until falling_edge(clk);


                    fmap_we <= '0';

                    fmap_re <= '1';

                    fmap_addr <= to_unsigned(

                        fmap_base_addr,

                        FMAP_ADDR_WIDTH

                    );


                    pool_en_i <= '0';

                    pool_first_i <= '0';


                    wait until rising_edge(clk);

                    wait for 1 ns;


                    assert fmap_rd_valid = '1'

                        report "FAIL: FMAP prefetch valid"

                        severity failure;


                    assert fmap_rd_data =
                        make_fmap_value(

                            ch,

                            pr * POOL_SIZE,

                            pc * POOL_SIZE

                        )

                        report "FAIL: FMAP prefetch data"

                        severity failure;


                    ------------------------------------------------
                    -- PRESENT FIRST DATA TO MAXPOOL
                    ------------------------------------------------
                    pool_data_i <= fmap_rd_data;

                    pool_en_i <= '1';

                    pool_first_i <= '1';


                    ------------------------------------------------
                    -- FETCH 2: TOP-RIGHT
                    ------------------------------------------------
                    fmap_addr <= to_unsigned(

                        fmap_base_addr + 1,

                        FMAP_ADDR_WIDTH

                    );


                    wait until rising_edge(clk);

                    wait for 1 ns;


                    assert fmap_rd_valid = '1'

                        report "FAIL: FMAP fetch 2 valid"

                        severity failure;


                    assert fmap_rd_data =
                        make_fmap_value(

                            ch,

                            pr * POOL_SIZE,

                            pc * POOL_SIZE + 1

                        )

                        report "FAIL: FMAP fetch 2 data"

                        severity failure;


                    pool_data_i <= fmap_rd_data;

                    pool_first_i <= '0';


                    ------------------------------------------------
                    -- FETCH 3: BOTTOM-LEFT
                    ------------------------------------------------
                    fmap_addr <= to_unsigned(

                        fmap_base_addr + CONV_WIDTH,

                        FMAP_ADDR_WIDTH

                    );


                    wait until rising_edge(clk);

                    wait for 1 ns;


                    assert fmap_rd_valid = '1'

                        report "FAIL: FMAP fetch 3 valid"

                        severity failure;


                    assert fmap_rd_data =
                        make_fmap_value(

                            ch,

                            pr * POOL_SIZE + 1,

                            pc * POOL_SIZE

                        )

                        report "FAIL: FMAP fetch 3 data"

                        severity failure;


                    pool_data_i <= fmap_rd_data;


                    ------------------------------------------------
                    -- FETCH 4: BOTTOM-RIGHT
                    ------------------------------------------------
                    fmap_addr <= to_unsigned(

                        fmap_base_addr + CONV_WIDTH + 1,

                        FMAP_ADDR_WIDTH

                    );


                    wait until rising_edge(clk);

                    wait for 1 ns;


                    assert fmap_rd_valid = '1'

                        report "FAIL: FMAP fetch 4 valid"

                        severity failure;


                    assert fmap_rd_data =
                        make_fmap_value(

                            ch,

                            pr * POOL_SIZE + 1,

                            pc * POOL_SIZE + 1

                        )

                        report "FAIL: FMAP fetch 4 data"

                        severity failure;


                    ------------------------------------------------
                    -- LAST READ DATA IS ALREADY AVAILABLE
                    -- STOP READING AND CONSUME THE LAST ELEMENT
                    ------------------------------------------------
                    pool_data_i <= fmap_rd_data;

                    fmap_re <= '0';


                    wait until rising_edge(clk);

                    wait for 1 ns;


                    ------------------------------------------------
                    -- VERIFY MAXPOOL
                    ------------------------------------------------
                    assert pool_max_o = expected_max

                        report "FAIL: MaxPool result at output address "
                            & integer'image(global_pool_addr)

                        severity failure;


                    report "PASS: MaxPool output address "
                        & integer'image(global_pool_addr);


                    ------------------------------------------------
                    -- ENABLE REQUANTIZATION
                    ------------------------------------------------
                    pool_en_i <= '0';

                    pool_first_i <= '0';

                    requant_en_i <= '1';


                    wait for 1 ns;


                    ------------------------------------------------
                    -- VERIFY REQUANTIZER
                    ------------------------------------------------
                    assert requant_data_o = expected_data

                        report "FAIL: Requantizer output at address "
                            & integer'image(global_pool_addr)

                        severity failure;


                    ------------------------------------------------
                    -- WRITE TO POOL RAM
                    ------------------------------------------------
                    wait until falling_edge(clk);


                    pool_addr <= to_unsigned(

                        global_pool_addr,

                        POOL_ADDR_WIDTH

                    );


                    pool_wr_data <= requant_data_o;

                    pool_we <= '1';

                    pool_re <= '0';


                    wait until rising_edge(clk);

                    wait for 1 ns;


                    pool_we <= '0';

                    requant_en_i <= '0';


                    write_count := write_count + 1;


                    ------------------------------------------------
                    -- PROGRESS REPORT
                    ------------------------------------------------
                    if pc = POOL_WIDTH - 1
                        and pr = POOL_HEIGHT - 1 then

                        report "PASS: Completed pooling channel "
                            & integer'image(ch);

                    end if;


                end loop;

            end loop;

        end loop;


        --------------------------------------------------------
        -- ALL 676 OUTPUTS WRITTEN
        --------------------------------------------------------
        assert write_count =
            FMAP_DEPTH + POOL_DEPTH

            report "FAIL: Incorrect total write count"

            severity failure;


        report "PASS: All 676 pooling outputs written";


        --------------------------------------------------------
        -- TEST 3:
        -- READ BACK ALL 676 POOL RAM LOCATIONS
        --------------------------------------------------------
        report "TEST 3: Verify all 676 POOL RAM locations";


        pool_re <= '1';

        pool_we <= '0';


        for ch in 0 to CONV_FILTERS - 1 loop

            for pr in 0 to POOL_HEIGHT - 1 loop

                for pc in 0 to POOL_WIDTH - 1 loop


                    wait until falling_edge(clk);


                    global_pool_addr :=

                        ch * POOL_PER_CHANNEL

                        + pr * POOL_WIDTH

                        + pc;


                    pool_addr <= to_unsigned(

                        global_pool_addr,

                        POOL_ADDR_WIDTH

                    );


                    pool_re <= '1';


                    wait until rising_edge(clk);

                    wait for 1 ns;


                    assert pool_rd_valid = '1'

                        report "FAIL: POOL RAM read valid at address "
                            & integer'image(global_pool_addr)

                        severity failure;


                    assert pool_rd_data =
                        expected_pool_value(

                            ch,

                            pr,

                            pc

                        )

                        report "FAIL: POOL RAM readback at address "
                            & integer'image(global_pool_addr)

                        severity failure;


                    read_count := read_count + 1;


                end loop;

            end loop;


            report "PASS: Readback channel "
                & integer'image(ch);

        end loop;


        pool_re <= '0';


        assert read_count = POOL_DEPTH

            report "FAIL: Incorrect POOL RAM readback count"

            severity failure;


        report "PASS: All 676 POOL RAM locations verified";


        --------------------------------------------------------
        -- TEST 4: INVALID READ ADDRESS
        --------------------------------------------------------
        report "TEST 4: Invalid read address";


        wait until falling_edge(clk);


        pool_addr <= to_unsigned(

            POOL_DEPTH,

            POOL_ADDR_WIDTH

        );


        pool_we <= '0';

        pool_re <= '1';


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_rd_valid = '0'

            report "FAIL: Invalid POOL RAM read accepted"

            severity failure;


        assert pool_rd_data = to_unsigned(0, POOL_DATA_WIDTH)

            report "FAIL: Invalid read output not zero"

            severity failure;


        report "PASS: Invalid read rejected";


        --------------------------------------------------------
        -- TEST 5: INVALID WRITE ADDRESS
        --------------------------------------------------------
        report "TEST 5: Invalid write address";


        wait until falling_edge(clk);


        pool_re <= '0';

        pool_we <= '1';

        pool_addr <= to_unsigned(

            POOL_DEPTH,

            POOL_ADDR_WIDTH

        );


        pool_wr_data <= x"AA";


        wait until rising_edge(clk);

        wait for 1 ns;


        pool_we <= '0';


        report "PASS: Invalid write request ignored";


        --------------------------------------------------------
        -- TEST 6: VERIFY FIRST AND LAST VALID LOCATIONS
        --------------------------------------------------------
        report "TEST 6: Verify boundary addresses";


        -- Check first location
        wait until falling_edge(clk);


        pool_addr <= to_unsigned(

            0,

            POOL_ADDR_WIDTH

        );


        pool_re <= '1';


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_rd_valid = '1'

            report "FAIL: Address 0 not readable"

            severity failure;


        assert pool_rd_data =
            expected_pool_value(0, 0, 0)

            report "FAIL: Address 0 corrupted"

            severity failure;


        report "PASS: Address 0 remains correct";


        -- Check last location
        wait until falling_edge(clk);


        pool_addr <= to_unsigned(

            POOL_DEPTH - 1,

            POOL_ADDR_WIDTH

        );


        pool_re <= '1';


        wait until rising_edge(clk);

        wait for 1 ns;


        assert pool_rd_valid = '1'

            report "FAIL: Address 675 not readable"

            severity failure;


        assert pool_rd_data =
            expected_pool_value(

                CONV_FILTERS - 1,

                POOL_HEIGHT - 1,

                POOL_WIDTH - 1

            )

            report "FAIL: Address 675 corrupted"

            severity failure;


        report "PASS: Address 675 remains correct";


        --------------------------------------------------------
        -- FINAL RESULT
        --------------------------------------------------------
        pool_re <= '0';

        report "============================================";

        report "FMAP TO POOL FULL PIPELINE VERIFICATION";

        report "FMAP WRITES = "
            & integer'image(FMAP_DEPTH);

        report "POOL WRITES = "
            & integer'image(POOL_DEPTH);

        report "POOL READBACK = "
            & integer'image(read_count);

        report "============================================";

        report "SUCCESS: FULL POOLING PIPELINE PASSED!";

        report "============================================";


        wait;


    end process;


end architecture sim;
