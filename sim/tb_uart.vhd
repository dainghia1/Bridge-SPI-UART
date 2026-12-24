--------------------------------------------------------------------------------
-- Testbench   : tb_uart
-- Description : Unit Testbench for uart_tx + uart_rx:
--                 1. 8-byte back-to-back loopback test
--                 2. Short start-bit glitch rejection test
--                 3. Bad stop-bit framing error (frame_err) detection test
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_uart is
end entity tb_uart;

architecture sim of tb_uart is
    constant CLK_PER_BIT : positive := 87;
    constant CLK_PERIOD  : time     := 100 ns; -- 10 MHz (matches tb_uart.v)
    constant BIT_TIME    : time     := CLK_PER_BIT * CLK_PERIOD;
    constant N           : positive := 8;
    type t_byte_arr is array (0 to N - 1) of std_logic_vector(7 downto 0);
    constant VECTORS : t_byte_arr := (
        0 => x"00", 1 => x"FF", 2 => x"12", 3 => x"13",
        4 => x"80", 5 => x"01", 6 => x"C1", 7 => x"3C"
    );

    signal clk        : std_logic := '0';
    signal rst        : std_logic := '1';
    signal start      : std_logic := '0';
    signal data_in    : std_logic_vector(7 downto 0) := (others => '0');
    signal tb_line    : std_logic := '1';
    signal tx         : std_logic;
    signal busy       : std_logic;
    signal rx_line    : std_logic;
    signal data_out   : std_logic_vector(7 downto 0);
    signal done       : std_logic;
    signal frame_err  : std_logic;

    signal received   : t_byte_arr := (others => (others => '0'));
    signal rx_count   : integer := 0;
    signal ferr_count : integer := 0;
    signal sim_done   : boolean := false;

    function to_hex8(b : std_logic_vector(7 downto 0)) return string is
        constant H : string(1 to 16) := "0123456789ABCDEF";
        variable r : string(1 to 2);
    begin
        r(1) := H(to_integer(unsigned(b(7 downto 4))) + 1);
        r(2) := H(to_integer(unsigned(b(3 downto 0))) + 1);
        return r;
    end function to_hex8;

begin

    clk     <= not clk after CLK_PERIOD / 2 when not sim_done else '0';
    rx_line <= tx and tb_line;

    dut_tx : entity work.uart_tx
        generic map (
            CLK_PER_BIT => CLK_PER_BIT
        )
        port map (
            clk     => clk,
            rst     => rst,
            start   => start,
            data_in => data_in,
            tx      => tx,
            busy    => busy
        );

    dut_rx : entity work.uart_rx
        generic map (
            CLK_PER_BIT => CLK_PER_BIT
        )
        port map (
            clk       => clk,
            rst       => rst,
            rx        => rx_line,
            data_out  => data_out,
            done      => done,
            frame_err => frame_err
        );

    -- Monitor received bytes and framing errors (single driver on rx_count/ferr_count)
    p_mon : process(clk)
    begin
        if rising_edge(clk) then
            if done = '1' then
                if rx_count < N then
                    received(rx_count) <= data_out;
                end if;
                rx_count <= rx_count + 1;
            end if;
            if frame_err = '1' then
                ferr_count <= ferr_count + 1;
            end if;
        end if;
    end process p_mon;

    -- Main Test Stimulus
    p_stim : process

        procedure send_byte(constant b : in std_logic_vector(7 downto 0)) is
        begin
            wait until falling_edge(clk);
            while busy = '1' loop
                wait until falling_edge(clk);
            end loop;
            data_in <= b;
            start   <= '1';
            wait until falling_edge(clk);
            start   <= '0';
        end procedure send_byte;

        procedure drive_frame(
            constant b        : in std_logic_vector(7 downto 0);
            constant stop_bit : in std_logic
        ) is
        begin
            tb_line <= '0';
            wait for BIT_TIME;
            for k in 0 to 7 loop
                tb_line <= b(k);
                wait for BIT_TIME;
            end loop;
            tb_line <= stop_bit;
            wait for BIT_TIME;
            tb_line <= '1';
        end procedure drive_frame;

        variable errors  : integer := 0;
        variable rx_base : integer := 0;
    begin
        wait for 500 ns;
        rst <= '0';
        wait for 500 ns;

        -- 1. Loopback, 8 bytes back-to-back
        for i in 0 to N - 1 loop
            send_byte(VECTORS(i));
        end loop;
        wait for 12 * BIT_TIME;

        if rx_count /= N then
            report "FAIL: received " & integer'image(rx_count) &
                   " bytes, expected " & integer'image(N) severity error;
            errors := errors + 1;
        end if;

        for i in 0 to N - 1 loop
            if received(i) /= VECTORS(i) then
                report "FAIL: byte " & integer'image(i) & ": sent " &
                       to_hex8(VECTORS(i)) & ", received " & to_hex8(received(i))
                    severity error;
                errors := errors + 1;
            end if;
        end loop;

        -- 2. Short glitch must be ignored
        rx_base := rx_count;
        tb_line <= '0';
        wait for 1000 ns;
        tb_line <= '1';
        wait for 12 * BIT_TIME;

        if (rx_count - rx_base) /= 0 then
            report "FAIL: glitch accepted as a start bit" severity error;
            errors := errors + 1;
        end if;

        -- 3. Bad stop bit must give frame_err and no valid data pulse
        drive_frame(x"5A", '0');
        wait for 2 * BIT_TIME;

        if ferr_count /= 1 or (rx_count - rx_base) /= 0 then
            report "FAIL: bad stop bit not detected" severity error;
            errors := errors + 1;
        end if;

        if errors = 0 then
            report "PASS: tb_uart" severity note;
        else
            report "FAIL: tb_uart, " & integer'image(errors) & " error(s)" severity error;
        end if;

        sim_done <= true;
        wait;
    end process p_stim;

end architecture sim;
