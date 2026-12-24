# Thiết kế Cầu nối Giao tiếp UART – SPI Song công bằng VHDL (FPGA)

Dự án thiết kế và kiểm chứng phần cứng mức RTL bằng ngôn ngữ **VHDL-93** cho bộ chuyển đổi giao thức hai chiều (**Full-Duplex UART-to-SPI Bridge**) trên FPGA, kèm bộ **Self-Checking Testbench** kiểm chứng độc lập từng khối và toàn hệ thống trên **Vivado Simulator (XSim)**.

---

## 1. Giới thiệu tổng quan

Trong các hệ thống nhúng và vi mạch số, máy tính (PC) thường giao tiếp qua chuẩn nối tiếp bất đồng bộ **UART**, trong khi nhiều cảm biến, bộ nhớ Flash, ADC/DAC và màn hình lại sử dụng chuẩn nối tiếp đồng bộ tốc độ cao **SPI**.

Hệ thống **`uart_spi_bridge_top`** đóng vai trò cầu nối phần cứng trực tiếp giữa hai chuẩn giao tiếp này:
1. **Chiều thuận (`UART → SPI`):** Thu khung dữ liệu nối tiếp **8N1 (LSB-first)** từ đường `uart_rx`, lọc nhiễu, tách lấy byte dữ liệu 8-bit và tự động kích hoạt `spi_master` phát ra bus SPI chuẩn **Mode 0 (MSB-first)** trên các chân `spi_cs_n`, `spi_sclk`, `spi_mosi`.
2. **Chiều ngược (`SPI → UART`):** Đồng thời trong phiên truyền SPI, byte phản hồi thu được từ thiết bị ngoại vi trên đường `spi_miso` được chuyển về khối `uart_tx` để đóng khung **8N1** và phát trả về máy tính qua đường `uart_tx`.

---

## 2. Kiến trúc hệ thống

![Sơ đồ khối kiến trúc hệ thống](docs/images/block_diagram.png)


---

## 3. Thông số kỹ thuật chính

| Hạng mục | Thông số thiết kế | Ghi chú |
|---|---|---|
| **Ngôn ngữ thiết kế** | VHDL-93 (IEEE 1164 & Numeric_Std) | Tổng hợp được trên mọi dòng FPGA (Xilinx Artix-7, Spartan-7...) |
| **Chuẩn giao tiếp UART** | 8N1 (1 Start, 8 Data, No Parity, 1 Stop) | Truyền bit thấp trước (**LSB-first**), đồng bộ 2-FF, lọc gai nhiễu Start bit, báo lỗi `frame_err` |
| **Chuẩn giao tiếp SPI** | Master Mode 0 (`CPOL = 0`, `CPHA = 0`) | Truyền bit cao trước (**MSB-first**), `CS_N` tích cực mức thấp có chu kỳ giữ `HOLD` |
| **Tham số tốc độ UART** | `CLK_PER_BIT = f_CLK / Baudrate` | Mặc định `868` (`115200 bps` @ `100 MHz`) hoặc `87` (`115200 bps` @ `10 MHz`) |
| **Tham số tốc độ SPI** | `f_SCLK = f_CLK / (2 * SPI_CLK_DIV)` | Mặc định `SPI_CLK_DIV = 16` (`3.125 MHz` @ `100 MHz`) |
| **Đồng bộ Reset** | Async Assert, Sync Release (2-FF) | Tích cực mức cao (`rst = '1'`), nhả đồng bộ theo sườn lên `clk` |

---

## 4. Cấu trúc thư mục Repository

```text
├── README.md                       # Tài liệu tổng quan dự án (Trang chủ)
├── rtl/                            # Mã nguồn phần cứng VHDL tổng hợp được
│   ├── uart_rx.vhd                 # Khối thu UART 8N1
│   ├── uart_tx.vhd                 # Khối phát UART 8N1
│   ├── spi_master.vhd              # Khối chủ SPI Mode 0
│   ├── uart_to_spi_bridge.vhd      # Máy trạng thái FSM điều phối cầu nối
│   └── uart_spi_bridge_top.vhd     # Khối đỉnh ghép nối toàn hệ thống
├── sim/                            # Mã nguồn kiểm chứng (Self-Checking Testbenches)
│   ├── spi_slave_model.vhd         # Mô hình giả lập ngoại vi SPI Slave Mode 0
│   ├── tb_uart.vhd                 # Kiểm thử đơn vị khối UART
│   ├── tb_spi.vhd                  # Kiểm thử đơn vị khối SPI
│   └── tb_bridge.vhd               # Kiểm chứng tích hợp toàn hệ thống Bridge
└── docs/                           # Tài liệu thiết kế & kiểm chứng chi tiết từng khối
    ├── 01_uart_module.md           # Chi tiết khối UART (uart_rx & uart_tx)
    ├── 02_spi_master_module.md     # Chi tiết khối SPI Master (spi_master)
    ├── 03_bridge_fsm_module.md     # Chi tiết khối Cầu nối & Top (bridge + top)
    └── images/                     # Hình ảnh RTL Schematic & Waveform mô phỏng
```

---

## 5. Tài liệu chi tiết từng khối & Kết quả Kiểm chứng (Verification)

Mỗi khối chức năng được tài liệu hóa riêng kèm sơ đồ FSM, bảng mô tả chân tín hiệu và kết quả mô phỏng tự kiểm tra (**Self-Checking Testbench**):

| STT | Khối chức năng | Mã nguồn RTL | Testbench kiểm chứng | Tài liệu chi tiết | Trạng thái |
|---|---|---|---|---|---|
| **1** | **Khối Thu/Phát UART (`8N1`)** | [rtl/uart_rx.vhd](rtl/uart_rx.vhd)<br>[rtl/uart_tx.vhd](rtl/uart_tx.vhd) | [sim/tb_uart.vhd](sim/tb_uart.vhd) | [**01. Tài liệu khối UART**](docs/01_uart_module.md) | `PASS: tb_uart` |
| **2** | **Khối Chủ SPI (`Mode 0`)** | [rtl/spi_master.vhd](rtl/spi_master.vhd) | [sim/tb_spi.vhd](sim/tb_spi.vhd)<br>[sim/spi_slave_model.vhd](sim/spi_slave_model.vhd) | [**02. Tài liệu khối SPI Master**](docs/02_spi_master_module.md) | `PASS: tb_spi` |
| **3** | **Khối Cầu nối FSM & Hệ thống** | [rtl/uart_to_spi_bridge.vhd](rtl/uart_to_spi_bridge.vhd)<br>[rtl/uart_spi_bridge_top.vhd](rtl/uart_spi_bridge_top.vhd) | [sim/tb_bridge.vhd](sim/tb_bridge.vhd) | [**03. Tài liệu khối Bridge & Top**](docs/03_bridge_fsm_module.md) | `PASS: tb_bridge` |

### Dạng sóng kiểm chứng toàn hệ thống (`tb_bridge`)
![Waveform tb_bridge](docs/images/wave_tb_bridge.jpg)

---

## 6. Hướng dẫn chạy mô phỏng trên Xilinx Vivado

1. Mở **Vivado** → chọn **Create Project** → chọn **RTL Project** (`Target language: VHDL`).
2. **Add Design Sources:** thêm toàn bộ 5 file `.vhd` trong thư mục `rtl/`.
3. **Add Simulation Sources:** thêm toàn bộ 4 file `.vhd` trong thư mục `sim/`.
4. Trong cây **Simulation Sources → sim_1**, chuột phải vào bài test muốn chạy (`tb_uart`, `tb_spi` hoặc `tb_bridge`) → chọn **Set as Top**.
5. Nhấn **Run Simulation → Run Behavioral Simulation**, sau đó bấm phím **`F3` (Run All)** trên thanh công cụ để chạy hết kịch bản và xem kết quả `PASS` tại cửa sổ **Tcl Console**.
