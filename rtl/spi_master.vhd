--------------------------------------------------------------------------------
-- Module      : spi_master
-- Translated  : From spi_master.v to synthesizable VHDL-93
-- Description : SPI Master, Mode 0 (CPOL = 0, CPHA = 0), MSB first.
--               f_SCLK = f_CLK / (2 * CLK_DIV).
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity spi_master is
    generic (
        CLK_DIV : positive := 16 -- 100 MHz / (2 * 16) = 3.125 MHz
    );
    port (
        clk           : in  std_logic;
        rst           : in  std_logic;
        start         : in  std_logic;
        mosi_data_in  : in  std_logic_vector(7 downto 0);
        miso_data_out : out std_logic_vector(7 downto 0);
        done          : out std_logic;
        busy          : out std_logic;
        sclk          : out std_logic;
        mosi          : out std_logic;
        miso          : in  std_logic;
        cs_n          : out std_logic
    );
end entity spi_master;

architecture rtl of spi_master is
    type t_state is (IDLE, TRANSFER, HOLD);
    signal state           : t_state := IDLE;
    signal div_count       : integer range 0 to 65535 := 0;
    signal bit_cnt         : integer range 0 to 7 := 0;
    signal shift_tx        : std_logic_vector(7 downto 0) := (others => '0');
    signal shift_rx        : std_logic_vector(7 downto 0) := (others => '0');
    signal s_miso_data_out : std_logic_vector(7 downto 0) := (others => '0');
    signal s_done          : std_logic := '0';
    signal s_sclk          : std_logic := '0';
    signal s_mosi          : std_logic := '0';
    signal s_cs_n          : std_logic := '1';

begin
    miso_data_out <= s_miso_data_out;
    done          <= s_done;
    sclk          <= s_sclk;
    mosi          <= s_mosi;
    cs_n          <= s_cs_n;
    busy          <= '0' when state = IDLE else '1';

    p_spi : process(clk, rst)
    begin
        if rst = '1' then
            state           <= IDLE;
            div_count       <= 0;
            bit_cnt         <= 0;
            shift_tx        <= (others => '0');
            shift_rx        <= (others => '0');
            s_miso_data_out <= (others => '0');
            s_done          <= '0';
            s_sclk          <= '0';
            s_mosi          <= '0';
            s_cs_n          <= '1';
        elsif rising_edge(clk) then
            s_done <= '0';

            case state is
                when IDLE =>
                    s_sclk <= '0';
                    s_cs_n <= '1';
                    if start = '1' then
                        shift_tx  <= mosi_data_in;
                        s_mosi    <= mosi_data_in(7);
                        s_cs_n    <= '0';
                        bit_cnt   <= 0;
                        div_count <= 0;
                        state     <= TRANSFER;
                    end if;
                when TRANSFER =>
                    if div_count = CLK_DIV - 1 then
                        div_count <= 0;
                        s_sclk    <= not s_sclk;
                        if s_sclk = '0' then
                            -- Rising edge of SCLK: sample MISO
                            shift_rx <= shift_rx(6 downto 0) & miso;
                        else
                            -- Falling edge of SCLK: shift out next MOSI bit
                            shift_tx <= shift_tx(6 downto 0) & '0';
                            s_mosi   <= shift_tx(6);
                            if bit_cnt = 7 then
                                bit_cnt <= 0;
                                state   <= HOLD;
                            else
                                bit_cnt <= bit_cnt + 1;
                            end if;
                        end if;
                    else
                        div_count <= div_count + 1;
                    end if;
                when HOLD =>
                    if div_count = CLK_DIV - 1 then
                        div_count       <= 0;
                        s_cs_n          <= '1';
                        s_miso_data_out <= shift_rx;
                        s_done          <= '1';
                        state           <= IDLE;
                    else
                        div_count <= div_count + 1;
                    end if;
            end case;
        end if;
    end process p_spi;

end architecture rtl;
