--------------------------------------------------------------------------------
-- Module      : uart_spi_bridge_top
-- Description : Top-level structural module connecting:
--                 1. Reset Synchronizer (async assert, sync release)
--                 2. uart_rx
--                 3. uart_to_spi_bridge
--                 4. spi_master
--                 5. uart_tx
-- Note        : Default CLK_PER_BIT = 868 (115200 baud @ 100 MHz Arty A7-35T)
--               and SPI_CLK_DIV = 16 (3.125 MHz SCLK @ 100 MHz).
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity uart_spi_bridge_top is
    generic (
        CLK_PER_BIT : integer  := 868;
        SPI_CLK_DIV : integer := 16
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic; -- Active-High reset (use BTN0 D9, or invert CK_RST)

        uart_rx   : in  std_logic;
        uart_tx   : out std_logic;

        spi_sclk  : out std_logic;
        spi_mosi  : out std_logic;
        spi_miso  : in  std_logic;
        spi_cs_n  : out std_logic;

        frame_err : out std_logic;
        
        dbg_rx_data     : out std_logic_vector(7 downto 0);
        dbg_spi_rx_data : out std_logic_vector(7 downto 0)
    );
end entity uart_spi_bridge_top;

architecture structural of uart_spi_bridge_top is

    signal rst_sync    : std_logic_vector(1 downto 0) := "11";
    signal rst_i       : std_logic;

    signal rx_done     : std_logic;
    signal rx_data     : std_logic_vector(7 downto 0);
    signal spi_start   : std_logic;
    signal spi_done    : std_logic;
    signal spi_tx_data : std_logic_vector(7 downto 0);
    signal spi_rx_data : std_logic_vector(7 downto 0);
    signal tx_start    : std_logic;
    signal tx_busy     : std_logic;
    signal tx_data     : std_logic_vector(7 downto 0);

begin
    dbg_rx_data     <= rx_data;
    dbg_spi_rx_data <= spi_rx_data;

    -- Async assert, sync release reset bridge
    p_rst_sync : process(clk, rst)
    begin
        if rst = '1' then
            rst_sync <= "11";
        elsif rising_edge(clk) then
            rst_sync <= rst_sync(0) & '0';
        end if;
    end process p_rst_sync;

    rst_i <= rst_sync(1);

    u_uart_rx : entity work.uart_rx
        generic map (
            CLK_PER_BIT => CLK_PER_BIT
        )
        port map (
            clk       => clk,
            rst       => rst_i,
            rx        => uart_rx,
            data_out  => rx_data,
            done      => rx_done,
            frame_err => frame_err
        );

    u_bridge : entity work.uart_to_spi_bridge
        port map (
            clk         => clk,
            rst         => rst_i,
            uart_done   => rx_done,
            uart_data   => rx_data,
            spi_done    => spi_done,
            spi_rx_data => spi_rx_data,
            spi_start   => spi_start,
            spi_tx_data => spi_tx_data,
            tx_start    => tx_start,
            tx_data     => tx_data,
            tx_busy     => tx_busy
        );

    u_spi_master : entity work.spi_master
        generic map (
            CLK_DIV => SPI_CLK_DIV
        )
        port map (
            clk           => clk,
            rst           => rst_i,
            start         => spi_start,
            mosi_data_in  => spi_tx_data,
            miso_data_out => spi_rx_data,
            done          => spi_done,
            busy          => open,
            sclk          => spi_sclk,
            mosi          => spi_mosi,
            miso          => spi_miso,
            cs_n          => spi_cs_n
        );

    u_uart_tx : entity work.uart_tx
        generic map (
            CLK_PER_BIT => CLK_PER_BIT
        )
        port map (
            clk     => clk,
            rst     => rst_i,
            start   => tx_start,
            data_in => tx_data,
            tx      => uart_tx,
            busy    => tx_busy
        );

end architecture structural;
