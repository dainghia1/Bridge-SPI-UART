--------------------------------------------------------------------------------
-- Module      : spi_slave_model
-- Translated  : From spi_slave_model.v to VHDL-93
-- Description : Simulation model of an SPI Slave (Mode 0: CPOL=0, CPHA=0,
--               MSB first). Tri-states MISO ('Z') when cs_n = '1'.
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity spi_slave_model is
    port (
        rst     : in  std_logic;
        sclk    : in  std_logic;
        cs_n    : in  std_logic;
        mosi    : in  std_logic;
        miso    : out std_logic;
        tx_byte : in  std_logic_vector(7 downto 0);
        rx_byte : out std_logic_vector(7 downto 0)
    );
end entity spi_slave_model;

architecture sim of spi_slave_model is

    signal shift_rx  : std_logic_vector(7 downto 0) := (others => '0');
    signal rx_cnt    : unsigned(2 downto 0) := (others => '0');
    signal tx_cnt    : unsigned(2 downto 0) := (others => '0');
    signal clear     : std_logic;
    signal s_rx_byte : std_logic_vector(7 downto 0) := (others => '0');

begin

    clear   <= rst or cs_n;
    rx_byte <= s_rx_byte;
    miso    <= 'Z' when cs_n = '1' else tx_byte(7 - to_integer(tx_cnt));

    -- Sample MOSI on SCLK rising edge
    p_rx : process(sclk, clear)
    begin
        if clear = '1' then
            rx_cnt <= (others => '0');
        elsif rising_edge(sclk) then
            shift_rx <= shift_rx(6 downto 0) & mosi;
            rx_cnt   <= rx_cnt + 1;
            if rx_cnt = "111" then
                s_rx_byte <= shift_rx(6 downto 0) & mosi;
            end if;
        end if;
    end process p_rx;

    -- Advance MISO bit index on SCLK falling edge
    p_tx : process(sclk, clear)
    begin
        if clear = '1' then
            tx_cnt <= (others => '0');
        elsif falling_edge(sclk) then
            tx_cnt <= tx_cnt + 1;
        end if;
    end process p_tx;

end architecture sim;
