--------------------------------------------------------------------------------
-- Testbench   : tb_bridge
-- Description : Full Integration Testbench for uart_spi_bridge_top +
--               spi_slave_model. Transmits 8 back-to-back UART frames from PC,
--               captures SPI MOSI bytes & loads distinct MISO replies, and
--               decodes all 8 echoed UART TX frames.
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_bridge is
end entity tb_bridge;

architecture sim of tb_bridge is

    constant CLK_PER_BIT : positive := 87;
    constant CLK_PERIOD  : time     := 100 ns; -- 10 MHz (matches tb_bridge.v)
    constant BIT_TIME    : time     := CLK_PER_BIT * CLK_PERIOD;
    constant N           : positive := 8;

    type t_byte_arr is array (0 to N - 1) of std_logic_vector(7 downto 0);
    constant SENT : t_byte_arr := (
        0 => x"12", 1 => x"13", 2 => x"80", 3 => x"00",
        4 => x"FF", 5 => x"6B", 6 => x"01", 7 => x"E7"
    );
    constant REPLY : t_byte_arr := (
        0 => x"C1", 1 => x"83", 2 => x"01", 3 => x"FF",
        4 => x"00", 5 => x"D2", 6 => x"80", 7 => x"18"
    );

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '1';
    signal uart_rx   : std_logic := '1';
    signal uart_tx   : std_logic;
    signal sclk      : std_logic;
    signal mosi      : std_logic;
    signal miso      : std_logic;
    signal cs_n      : std_logic;
    signal frame_err : std_logic;
    signal slave_tx  : std_logic_vector(7 downto 0) := REPLY(0);
    signal slave_rx  : std_logic_vector(7 downto 0);

    signal slave_got : t_byte_arr := (others => (others => '0'));
    signal echoed    : t_byte_arr := (others => (others => '0'));
    signal xfers     : integer := 0;
    signal echoes    : integer := 0;
    signal sim_done  : boolean := false;

    function to_hex8(b : std_logic_vector(7 downto 0)) return string is
        constant H : string(1 to 16) := "0123456789ABCDEF";
        variable r : string(1 to 2);
    begin
        r(1) := H(to_integer(unsigned(b(7 downto 4))) + 1);
        r(2) := H(to_integer(unsigned(b(3 downto 0))) + 1);
        return r;
    end function to_hex8;

begin

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.uart_spi_bridge_top
        generic map (
            CLK_PER_BIT => CLK_PER_BIT,
            SPI_CLK_DIV => 4
        )
        port map (
            clk       => clk,
            rst       => rst,
            uart_rx   => uart_rx,
            uart_tx   => uart_tx,
            spi_sclk  => sclk,
            spi_mosi  => mosi,
            spi_miso  => miso,
            spi_cs_n  => cs_n,
            frame_err => frame_err
        );

    slave : entity work.spi_slave_model
        port map (
            rst     => rst,
            sclk    => sclk,
            cs_n    => cs_n,
            mosi    => mosi,
            miso    => miso,
            tx_byte => slave_tx,
            rx_byte => slave_rx
        );

    -- Record each SPI transfer and load the next MISO reply (single driver)
    p_spi_track : process(rst, cs_n)
        variable v_in_xfer : boolean := false;
        variable v_xfers   : integer := 0;
    begin
        if rst = '1' then
            v_in_xfer := false;
            v_xfers   := 0;
            xfers     <= 0;
            slave_tx  <= REPLY(0);
        elsif falling_edge(cs_n) then
            v_in_xfer := true;
        elsif rising_edge(cs_n) then
            if v_in_xfer then
                v_in_xfer := false;
                if v_xfers < N then
                    slave_got(v_xfers) <= slave_rx;
                end if;
                v_xfers := v_xfers + 1;
                xfers   <= v_xfers;
                if v_xfers < N then
                    slave_tx <= REPLY(v_xfers);
                end if;
            end if;
        end if;
    end process p_spi_track;

    -- Decode the UART reply line (single driver on echoed/echoes)
    p_uart_decode : process
        variable b        : std_logic_vector(7 downto 0) := (others => '0');
        variable v_echoes : integer := 0;
    begin
        wait until falling_edge(uart_tx);
        wait for BIT_TIME / 2;
        if uart_tx = '0' then
            for j in 0 to 7 loop
                wait for BIT_TIME;
                b(j) := uart_tx;
            end loop;
            wait for BIT_TIME;
            if v_echoes < N then
                echoed(v_echoes) <= b;
            end if;
            v_echoes := v_echoes + 1;
            echoes   <= v_echoes;
        end if;
    end process p_uart_decode;

    -- Main Stimulus & Final Checker
    p_stim : process

        procedure send_frame(constant d : in std_logic_vector(7 downto 0)) is
        begin
            uart_rx <= '0';
            wait for BIT_TIME;
            for k in 0 to 7 loop
                uart_rx <= d(k);
                wait for BIT_TIME;
            end loop;
            uart_rx <= '1';
            wait for BIT_TIME;
        end procedure send_frame;

        variable errors : integer := 0;
    begin
        wait for 500 ns;
        rst <= '0';
        wait for 2 * BIT_TIME;

        for i in 0 to N - 1 loop
            send_frame(SENT(i));
        end loop;
        wait for 15 * BIT_TIME;

        if (xfers /= N) or (echoes /= N) then
            report "FAIL: " & integer'image(xfers) & " SPI transfers, " &
                   integer'image(echoes) & " UART replies, expected " &
                   integer'image(N) severity error;
            errors := errors + 1;
        end if;

        for i in 0 to N - 1 loop
            if (slave_got(i) /= SENT(i)) or (echoed(i) /= REPLY(i)) then
                report "FAIL: byte " & integer'image(i) & ": slave got " &
                       to_hex8(slave_got(i)) & " (exp " & to_hex8(SENT(i)) &
                       "), reply " & to_hex8(echoed(i)) & " (exp " &
                       to_hex8(REPLY(i)) & ")" severity error;
                errors := errors + 1;
            end if;
        end loop;

        if errors = 0 then
            report "PASS: tb_bridge" severity note;
        else
            report "FAIL: tb_bridge, " & integer'image(errors) & " error(s)" severity error;
        end if;

        sim_done <= true;
        wait;
    end process p_stim;

end architecture sim;
