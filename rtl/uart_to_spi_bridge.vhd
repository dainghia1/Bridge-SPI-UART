--------------------------------------------------------------------------------
-- Module      : uart_to_spi_bridge
-- Description : Sends each received UART byte to the SPI master and returns
--               the SPI slave's reply byte back over UART TX.
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity uart_to_spi_bridge is
    port (
        clk         : in  std_logic;
        rst         : in  std_logic;

        uart_done   : in  std_logic;
        uart_data   : in  std_logic_vector(7 downto 0);

        spi_done    : in  std_logic;
        spi_rx_data : in  std_logic_vector(7 downto 0);
        spi_start   : out std_logic;
        spi_tx_data : out std_logic_vector(7 downto 0);

        tx_start    : out std_logic;
        tx_data     : out std_logic_vector(7 downto 0);
        tx_busy     : in  std_logic
    );
end entity uart_to_spi_bridge;

architecture rtl of uart_to_spi_bridge is
    type t_state is (IDLE, WAIT_SPI, SEND_UART);
    signal state         : t_state := IDLE;
    signal s_spi_start   : std_logic := '0';
    signal s_spi_tx_data : std_logic_vector(7 downto 0) := (others => '0');
    signal s_tx_start    : std_logic := '0';
    signal s_tx_data     : std_logic_vector(7 downto 0) := (others => '0');

begin
    spi_start   <= s_spi_start;
    spi_tx_data <= s_spi_tx_data;
    tx_start    <= s_tx_start;
    tx_data     <= s_tx_data;

    p_fsm : process(clk, rst)
    begin
        if rst = '1' then
            state         <= IDLE;
            s_spi_start   <= '0';
            s_spi_tx_data <= (others => '0');
            s_tx_start    <= '0';
            s_tx_data     <= (others => '0');
        elsif rising_edge(clk) then
            s_spi_start <= '0';
            s_tx_start  <= '0';

            case state is
                when IDLE =>
                    if uart_done = '1' then
                        s_spi_tx_data <= uart_data;
                        s_spi_start   <= '1';
                        state         <= WAIT_SPI;
                    end if;
                when WAIT_SPI =>
                    if spi_done = '1' then
                        s_tx_data <= spi_rx_data;
                        state     <= SEND_UART;
                    end if;
                when SEND_UART =>
                    if tx_busy = '0' then
                        s_tx_start <= '1';
                        state      <= IDLE;
                    end if;
            end case;
        end if;
    end process p_fsm;

end architecture rtl;
