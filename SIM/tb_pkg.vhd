
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.cnn_pkg.all;

entity tb_pkg is
end entity tb_pkg;

architecture sim of tb_pkg is
begin

    process
    begin

        assert IMG_PIXELS = 784
            report "ERROR: IMG_PIXELS"
            severity failure;

        assert CONV_WIDTH = 26
            report "ERROR: CONV_WIDTH"
            severity failure;

        assert CONV_HEIGHT = 26
            report "ERROR: CONV_HEIGHT"
            severity failure;

        assert FMAP_DEPTH = 2704
            report "ERROR: FMAP_DEPTH"
            severity failure;

        assert POOL_DEPTH = 676
            report "ERROR: POOL_DEPTH"
            severity failure;

        assert FC_WEIGHT_DEPTH = 6760
            report "ERROR: FC_WEIGHT_DEPTH"
            severity failure;

        assert UART_CLKS_PER_BIT = 434
            report "ERROR: UART_CLKS_PER_BIT"
            severity failure;

        report "SUCCESS: CNN package verification passed!"
            severity note;

        wait for 10 ns;
        wait;

    end process;

end architecture sim;
