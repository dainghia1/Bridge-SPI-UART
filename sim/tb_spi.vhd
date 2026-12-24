--------------------------------------------------------------------------------
-- Testbench   : tb_spi
-- Description : Unit Testbench for spi_master + spi_slave_model using 8
--               non-bit-palindrome byte pairs to verify MSB-first Mode 0 timing.
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_spi is
end entity tb_spi;

architecture sim of tb_spi is

    constant N          : positive := 8;
    constant CLK_PERIOD : time     := 10 ns; -- 100 MHz (matches #5 clk = ~clk)

    type t_byte_arr is array (0 to N - 1) of std_logic_vector(7 downto 0);
    constant MASTER_VEC : t_byte_arr := (
        0 => x"12", 1 => x"13", 2 => x"80", 3 => x"01",
        4 => x"00", 5 => x"FF", 6 => x"6B", 7 => x"E7"
    );
    constant SLAVE_VEC  : t_byte_arr := (
        0 => x"C1", 1 => x"83", 2 => x"01", 3 => x"80",
        4 => x"FF", 5 => x"00", 6 => x"D2", 7 => x"18"
    );

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '1';
    signal start     : std_logic := '0';
    signal mosi_data : std_logic_vector(7 downto 0) := (others => '0');
    signal slave_tx  : std_logic_vector(7 downto 0) := (others => '0');
    signal miso_data : std_logic_vector(7 downto 0);
    signal slave_rx  : std_logic_vector(7 downto 0);
    signal done      : std_logic;
    signal busy      : std_logic;
    signal sclk      : std_logic;
    signal mosi      : std_logic;
    signal miso      : std_logic;
    signal cs_n      : std_logic;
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

    dut : entity work.spi_master
        generic map (
            CLK_DIV => 4
        )
        port map (
            clk           => clk,
            rst           => rst,
            start         => start,
            mosi_data_in  => mosi_data,
            miso_data_out => miso_data,
            done          => done,
            busy          => busy,
            sclk          => sclk,
            mosi          => mosi,
            miso          => miso,
            cs_n          => cs_n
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

    p_stim : process
        variable errors : integer := 0;
    begin
        wait for 50 ns;
        rst <= '0';
        wait for 50 ns;

        for i in 0 to N - 1 loop
            wait until falling_edge(clk);
            mosi_data <= MASTER_VEC(i);
            slave_tx  <= SLAVE_VEC(i);
            start     <= '1';
            wait until falling_edge(clk);
            start     <= '0';
            wait until rising_edge(done);
            wait until falling_edge(clk);

            if (miso_data /= SLAVE_VEC(i)) or (slave_rx /= MASTER_VEC(i)) then
                report "FAIL: xfer " & integer'image(i) & ": master got " &
                       to_hex8(miso_data) & " (exp " & to_hex8(SLAVE_VEC(i)) &
                       "), slave got " & to_hex8(slave_rx) & " (exp " &
                       to_hex8(MASTER_VEC(i)) & ")" severity error;
                errors := errors + 1;
            end if;
        end loop;

        if errors = 0 then
            report "PASS: tb_spi" severity note;
        else
            report "FAIL: tb_spi, " & integer'image(errors) & " error(s)" severity error;
        end if;

        sim_done <= true;
        wait;
    end process p_stim;

end architecture sim;
