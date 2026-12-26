--Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
--Copyright 2022-2025 Advanced Micro Devices, Inc. All Rights Reserved.
----------------------------------------------------------------------------------
--Tool Version: Vivado v.2025.2 (win64) Build 6299465 Fri Nov 14 19:35:11 GMT 2025
--Date        : Sat Dec 26 14:31:08 2026
--Host        : LAPTOP-3D88E9SB running 64-bit major release  (build 9200)
--Command     : generate_target design_1_wrapper.bd
--Design      : design_1_wrapper
--Purpose     : IP block netlist
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
library UNISIM;
use UNISIM.VCOMPONENTS.ALL;
entity design_1_wrapper is
  port (
    clk_0 : in STD_LOGIC;
    frame_err_0 : out STD_LOGIC;
    rst_0 : in STD_LOGIC;
    spi_cs_n_0 : out STD_LOGIC;
    spi_miso_0 : in STD_LOGIC;
    spi_mosi_0 : out STD_LOGIC;
    spi_sclk_0 : out STD_LOGIC;
    uart_rx_0 : in STD_LOGIC;
    uart_tx_0 : out STD_LOGIC
  );
end design_1_wrapper;

architecture STRUCTURE of design_1_wrapper is
  component design_1 is
  port (
    clk_0 : in STD_LOGIC;
    frame_err_0 : out STD_LOGIC;
    rst_0 : in STD_LOGIC;
    spi_cs_n_0 : out STD_LOGIC;
    spi_miso_0 : in STD_LOGIC;
    spi_mosi_0 : out STD_LOGIC;
    spi_sclk_0 : out STD_LOGIC;
    uart_rx_0 : in STD_LOGIC;
    uart_tx_0 : out STD_LOGIC
  );
  end component design_1;
begin
design_1_i: component design_1
     port map (
      clk_0 => clk_0,
      frame_err_0 => frame_err_0,
      rst_0 => rst_0,
      spi_cs_n_0 => spi_cs_n_0,
      spi_miso_0 => spi_miso_0,
      spi_mosi_0 => spi_mosi_0,
      spi_sclk_0 => spi_sclk_0,
      uart_rx_0 => uart_rx_0,
      uart_tx_0 => uart_tx_0
    );
end STRUCTURE;
