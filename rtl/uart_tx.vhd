--------------------------------------------------------------------------------
-- Module      : uart_tx
-- Description : UART Transmitter, 8N1, LSB first.
-- Note        : For Arty A7-35T (100 MHz clock):
--                 - 115200 baud -> CLK_PER_BIT = 868
--                 - 9600 baud   -> CLK_PER_BIT = 10417
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity uart_tx is
    generic (
        CLK_PER_BIT : positive := 868
    );
    port (
        clk     : in  std_logic;
        rst     : in  std_logic;
        start   : in  std_logic;
        data_in : in  std_logic_vector(7 downto 0);
        tx      : out std_logic;
        busy    : out std_logic
    );
end entity uart_tx;

architecture rtl of uart_tx is
    signal clk_count : integer range 0 to 65535 := 0;
    signal bit_index : integer range 0 to 9 := 0;
    signal tx_shift  : std_logic_vector(8 downto 0) := (others => '1');
    signal s_tx      : std_logic := '1';
    signal s_busy    : std_logic := '0';

begin
    tx   <= s_tx;
    busy <= s_busy;

    p_tx : process(clk, rst)
    begin
        if rst = '1' then
            s_tx      <= '1';
            s_busy    <= '0';
            clk_count <= 0;
            bit_index <= 0;
            tx_shift  <= (others => '1');
        elsif rising_edge(clk) then
            if s_busy = '0' then
                s_tx <= '1';
                if start = '1' then
                    tx_shift  <= '1' & data_in; -- 8 data bits followed by stop bit '1'
                    s_tx      <= '0';           -- Start bit '0'
                    s_busy    <= '1';
                    clk_count <= 0;
                    bit_index <= 0;
                end if;
            elsif clk_count < CLK_PER_BIT - 1 then
                clk_count <= clk_count + 1;
            else
                clk_count <= 0;
                if bit_index = 9 then
                    s_busy <= '0';
                else
                    s_tx      <= tx_shift(0);
                    tx_shift  <= '1' & tx_shift(8 downto 1);
                    bit_index <= bit_index + 1;
                end if;
            end if;
        end if;
    end process p_tx;

end architecture rtl;
