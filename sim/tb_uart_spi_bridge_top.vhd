--------------------------------------------------------------------------------
-- Testbench   : tb_uart_spi_bridge_top
-- Description : Self-checking VHDL Testbench for the 5 translated VHDL modules.
--               Uses CLK_PER_BIT = 20 and SPI_CLK_DIV = 2 for fast simulation
--               (finishes all 4 bidirectional tests in ~20 us!).
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_uart_spi_bridge_top is
end entity tb_uart_spi_bridge_top;

architecture sim of tb_uart_spi_bridge_top is

    constant C_CLK_PERIOD  : time     := 10 ns; -- 100 MHz
    constant C_CLK_PER_BIT : positive := 20;    -- Fast sim: 200 ns per UART bit
    constant C_BIT_TIME    : time     := C_CLK_PER_BIT * C_CLK_PERIOD;
    constant C_SPI_DIV     : positive := 2;

    signal clk        : std_logic := '0';
    signal rst        : std_logic := '1';
    signal uart_rx_in : std_logic := '1';
    signal uart_tx_o  : std_logic;
    signal spi_sclk   : std_logic;
    signal spi_mosi   : std_logic;
    signal spi_miso   : std_logic := '0';
    signal spi_cs_n   : std_logic;
    signal frame_err  : std_logic;

    signal slave_tx_load     : std_logic_vector(7 downto 0) := x"5A";
    signal slave_rx_captured : std_logic_vector(7 downto 0) := x"00";
    signal pc_rx_captured    : std_logic_vector(7 downto 0) := x"00";
    signal pc_rx_tgl         : std_logic := '0';
    signal sim_done          : boolean := false;
    signal err_count         : natural := 0;

    type t_pair is record
        u_tx : std_logic_vector(7 downto 0);
        s_tx : std_logic_vector(7 downto 0);
    end record;
    type t_pair_arr is array (0 to 3) of t_pair;
    constant TESTS : t_pair_arr := (
        0 => (x"A5", x"5A"),
        1 => (x"3C", x"C3"),
        2 => (x"81", x"18"),
        3 => (x"42", x"4F")
    );

begin

    clk <= not clk after C_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.uart_spi_bridge_top
        generic map (
            CLK_PER_BIT => C_CLK_PER_BIT,
            SPI_CLK_DIV => C_SPI_DIV
        )
        port map (
            clk       => clk,
            rst       => rst,
            uart_rx   => uart_rx_in,
            uart_tx   => uart_tx_o,
            spi_sclk  => spi_sclk,
            spi_mosi  => spi_mosi,
            spi_miso  => spi_miso,
            spi_cs_n  => spi_cs_n,
            frame_err => frame_err
        );

    -- SPI Mode 0 Slave BFM
    p_spi_slave : process(spi_cs_n, spi_sclk)
        variable bit_idx : integer := 7;
        variable rx_reg  : std_logic_vector(7 downto 0) := (others => '0');
        variable tx_reg  : std_logic_vector(7 downto 0) := (others => '0');
    begin
        if spi_cs_n = '1' then
            spi_miso <= '0';
            bit_idx  := 7;
        else
            if falling_edge(spi_cs_n) then
                tx_reg   := slave_tx_load;
                bit_idx  := 7;
                spi_miso <= slave_tx_load(7);
            end if;
            if rising_edge(spi_sclk) then
                if bit_idx >= 0 and bit_idx <= 7 then
                    rx_reg(bit_idx) := spi_mosi;
                    if bit_idx = 0 then
                        slave_rx_captured <= rx_reg;
                    end if;
                end if;
            end if;
            if falling_edge(spi_sclk) then
                if bit_idx > 0 then
                    bit_idx  := bit_idx - 1;
                    spi_miso <= tx_reg(bit_idx);
                else
                    bit_idx  := -1;
                end if;
            end if;
        end if;
    end process p_spi_slave;

    -- Concurrent UART 8N1 Receiver Monitor on uart_tx_o (Full-Duplex)
    p_uart_mon : process
        variable tmp : std_logic_vector(7 downto 0) := (others => '0');
    begin
        wait until falling_edge(uart_tx_o);
        wait for C_BIT_TIME / 2;
        if uart_tx_o = '0' then
            for k in 0 to 7 loop
                wait for C_BIT_TIME;
                tmp(k) := uart_tx_o;
            end loop;
            wait for C_BIT_TIME;
            if uart_tx_o = '1' then
                pc_rx_captured <= tmp;
                pc_rx_tgl      <= not pc_rx_tgl;
            end if;
        end if;
    end process p_uart_mon;

    -- Stimulus & Self-Checking Process
    p_stim : process
        procedure send_uart(constant b : in std_logic_vector(7 downto 0)) is
        begin
            uart_rx_in <= '0';
            wait for C_BIT_TIME;
            for k in 0 to 7 loop
                uart_rx_in <= b(k);
                wait for C_BIT_TIME;
            end loop;
            uart_rx_in <= '1';
            wait for C_BIT_TIME;
        end procedure;

        variable prev_tgl : std_logic;
    begin
        rst <= '1';
        wait for 100 ns;
        rst <= '0';
        wait for 100 ns;

        for i in TESTS'range loop
            slave_tx_load <= TESTS(i).s_tx;
            prev_tgl      := pc_rx_tgl;
            wait for 50 ns;

            send_uart(TESTS(i).u_tx);

            if pc_rx_tgl = prev_tgl then
                wait on pc_rx_tgl for 20 * C_BIT_TIME;
            end if;
            wait for 20 ns;

            if (pc_rx_tgl /= prev_tgl) and
               (slave_rx_captured = TESTS(i).u_tx) and
               (pc_rx_captured = TESTS(i).s_tx) then
                report "[PASS] Test " & integer'image(i + 1) &
                       ": UART_IN=" & integer'image(to_integer(unsigned(TESTS(i).u_tx))) &
                       " -> SPI_MOSI=" & integer'image(to_integer(unsigned(slave_rx_captured))) &
                       " | SPI_MISO=" & integer'image(to_integer(unsigned(TESTS(i).s_tx))) &
                       " -> UART_OUT=" & integer'image(to_integer(unsigned(pc_rx_captured)))
                    severity note;
            else
                err_count <= err_count + 1;
                report "[FAIL] Test " & integer'image(i + 1) severity error;
            end if;
            wait for 2 * C_BIT_TIME;
        end loop;

        if err_count = 0 then
            report "================ KET QUA: TAT CA 4 TEST DEU DUNG ================" severity note;
        else
            report "================ KET QUA: CO LOI XAY RA ================" severity error;
        end if;
        sim_done <= true;
        wait;
    end process p_stim;

end architecture sim;
