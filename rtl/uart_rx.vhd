--------------------------------------------------------------------------------
-- Module      : uart_rx
-- Description : UART Receiver, 8N1, LSB first, with 2-FF CDC synchronizer,
--               mid-start-bit glitch rejection, and framing error flag.
-- Note        : For Arty A7-35T (100 MHz clock):
--                 - 115200 baud -> CLK_PER_BIT = 868
--                 - 9600 baud   -> CLK_PER_BIT = 10417)
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity uart_rx is
    generic (
        CLK_PER_BIT : positive := 868
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        rx        : in  std_logic;
        data_out  : out std_logic_vector(7 downto 0);
        done      : out std_logic;
        frame_err : out std_logic
    );
end entity uart_rx;

architecture rtl of uart_rx is

    type t_state is (IDLE, START, DATA, STOP);
    signal state       : t_state := IDLE;

    signal clk_count   : integer range 0 to 65535 := 0;
    signal bit_index   : integer range 0 to 7 := 0;
    signal rx_shift    : std_logic_vector(7 downto 0) := (others => '0');

    signal rx_meta     : std_logic := '1';
    signal rx_sync     : std_logic := '1';
    signal rx_prev     : std_logic := '1';

    signal s_data_out  : std_logic_vector(7 downto 0) := (others => '0');
    signal s_done      : std_logic := '0';
    signal s_frame_err : std_logic := '0';

begin

    data_out  <= s_data_out;
    done      <= s_done;
    frame_err <= s_frame_err;

    -- 2-FF Synchronizer + falling-edge history register
    p_sync : process(clk, rst)
    begin
        if rst = '1' then
            rx_meta <= '1';
            rx_sync <= '1';
            rx_prev <= '1';
        elsif rising_edge(clk) then
            rx_meta <= rx;
            rx_sync <= rx_meta;
            rx_prev <= rx_sync;
        end if;
    end process p_sync;

    -- UART 8N1 Receiver FSM
    p_rx : process(clk, rst)
    begin
        if rst = '1' then
            state       <= IDLE;
            clk_count   <= 0;
            bit_index   <= 0;
            rx_shift    <= (others => '0');
            s_data_out  <= (others => '0');
            s_done      <= '0';
            s_frame_err <= '0';
        elsif rising_edge(clk) then
            s_done      <= '0';
            s_frame_err <= '0';

            case state is
                when IDLE =>
                    clk_count <= 0;
                    if rx_prev = '1' and rx_sync = '0' then
                        state <= START;
                    end if;

                when START =>
                    if clk_count = (CLK_PER_BIT - 1) / 2 then
                        clk_count <= 0;
                        bit_index <= 0;
                        if rx_sync = '1' then
                            state <= IDLE; -- Ignore short start-bit glitch
                        else
                            state <= DATA;
                        end if;
                    else
                        clk_count <= clk_count + 1;
                    end if;

                when DATA =>
                    if clk_count = CLK_PER_BIT - 1 then
                        clk_count <= 0;
                        rx_shift  <= rx_sync & rx_shift(7 downto 1);
                        if bit_index = 7 then
                            bit_index <= 0;
                            state     <= STOP;
                        else
                            bit_index <= bit_index + 1;
                        end if;
                    else
                        clk_count <= clk_count + 1;
                    end if;

                when STOP =>
                    if clk_count = CLK_PER_BIT - 1 then
                        clk_count <= 0;
                        if rx_sync = '1' then
                            s_data_out <= rx_shift;
                            s_done     <= '1';
                        else
                            s_frame_err <= '1';
                        end if;
                        state <= IDLE;
                    else
                        clk_count <= clk_count + 1;
                    end if;
            end case;
        end if;
    end process p_rx;

end architecture rtl;
