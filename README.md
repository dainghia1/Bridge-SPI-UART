# Thiết kế Cầu nối Giao tiếp UART – SPI Song công bằng VHDL (FPGA)

Dự án thiết kế, mô phỏng kiểm chứng và triển khai thực nghiệm phần cứng mức RTL bằng ngôn ngữ **VHDL-93** cho bộ chuyển đổi giao thức hai chiều (**Full-Duplex UART-to-SPI Bridge**) trên FPGA, kiểm chứng tự động bằng **Self-Checking Testbench** trên **Vivado Simulator (XSim)** và đo kiểm dạng sóng thời gian thực bằng lõi **ILA (Integrated Logic Analyzer)** trên bo mạch **Digilent Arty A7-35T**.

> 🎥 **Video Demo Thực nghiệm trên Kit FPGA Arty A7-35T:** **[https://drive.google.com/file/d/1vBvpefkVVmPKoxZoOTwfW68CEUYHUcIx/view?usp=drive_link]()**

---

## 1. Giới thiệu tổng quan

Trong các hệ thống nhúng và vi mạch số, máy tính (PC) thường giao tiếp qua chuẩn nối tiếp bất đồng bộ **UART**, trong khi nhiều cảm biến, bộ nhớ Flash, ADC/DAC và màn hình lại sử dụng chuẩn nối tiếp đồng bộ tốc độ cao **SPI**.

Hệ thống **`uart_spi_bridge_top`** đóng vai trò cầu nối phần cứng trực tiếp giữa hai chuẩn giao tiếp này:
1. **Chiều thuận (`UART → SPI`):** Thu khung dữ liệu nối tiếp **8N1 (LSB-first)** từ đường `uart_rx`, lọc nhiễu, tách lấy byte dữ liệu 8-bit và tự động kích hoạt `spi_master` phát ra bus SPI chuẩn **Mode 0 (MSB-first)** trên các chân `spi_cs_n`, `spi_sclk`, `spi_mosi`.
2. **Chiều ngược (`SPI → UART`):** Đồng thời trong phiên truyền SPI, byte phản hồi thu được từ thiết bị ngoại vi trên đường `spi_miso` được chuyển về khối `uart_tx` để đóng khung **8N1** và phát trả về máy tính qua đường `uart_tx`.

---

## 2. Kiến trúc hệ thống

![Sơ đồ khối kiến trúc hệ thống](docs/images/block_diagram.jpg)

---

## 3. Thông số kỹ thuật chính

| Hạng mục | Thông số thiết kế | Ghi chú |
|---|---|---|
| **Ngôn ngữ thiết kế** | VHDL-93 (IEEE 1164 & Numeric_Std) | Tổng hợp trực tiếp trên FPGA (Xilinx Artix-7 `xc7a35ticsg324-1L`) |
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
├── bd/                             # Thiết kế Block Design ghép nối ILA test trên Kit
│   ├── design_1.tcl                # Kịch bản Tcl dựng lại sơ đồ Block Design + ILA
│   └── design_1_wrapper.vhd        # Wrapper mức đỉnh nạp xuống Kit Arty A7-35T
├── docs/                           # Tài liệu thiết kế & kiểm chứng chi tiết từng khối
│   ├── 01_uart_module.md           # Chi tiết khối UART (uart_rx & uart_tx)
│   ├── 02_spi_master_module.md     # Chi tiết khối SPI Master (spi_master)
│   ├── 03_bridge_fsm_module.md     # Chi tiết khối Cầu nối & Top (bridge + top)
│   └── images/                     # Lưu đồ thuật toán, Waveform mô phỏng & ILA thực tế
└── BaoCao_Latex/                   # Mã nguồn báo cáo LaTeX hoàn chỉnh
```

---

## 5. Tài liệu chi tiết từng khối & Kết quả Mô phỏng (XSim Verification)

Mỗi khối chức năng được tài liệu hóa riêng kèm lưu đồ thuật toán FSM, bảng mô tả chân tín hiệu và kết quả mô phỏng tự kiểm tra (**Self-Checking Testbench**):

| STT | Khối chức năng | Mã nguồn RTL | Testbench kiểm chứng | Tài liệu chi tiết | Trạng thái |
|---|---|---|---|---|---|
| **1** | **Khối Thu/Phát UART (`8N1`)** | [rtl/uart_rx.vhd](rtl/uart_rx.vhd)<br>[rtl/uart_tx.vhd](rtl/uart_tx.vhd) | [sim/tb_uart.vhd](sim/tb_uart.vhd) | [**01. Tài liệu khối UART**](docs/01_uart_module.md) | `PASS: tb_uart` |
| **2** | **Khối Chủ SPI (`Mode 0`)** | [rtl/spi_master.vhd](rtl/spi_master.vhd) | [sim/tb_spi.vhd](sim/tb_spi.vhd)<br>[sim/spi_slave_model.vhd](sim/spi_slave_model.vhd) | [**02. Tài liệu khối SPI Master**](docs/02_spi_master_module.md) | `PASS: tb_spi` |
| **3** | **Khối Cầu nối FSM & Hệ thống** | [rtl/uart_to_spi_bridge.vhd](rtl/uart_to_spi_bridge.vhd)<br>[rtl/uart_spi_bridge_top.vhd](rtl/uart_spi_bridge_top.vhd) | [sim/tb_bridge.vhd](sim/tb_bridge.vhd) | [**03. Tài liệu khối Bridge & Top**](docs/03_bridge_fsm_module.md) | `PASS: tb_bridge` |

### Dạng sóng mô phỏng kiểm chứng toàn hệ thống (`tb_bridge`)
![Waveform tb_bridge](docs/images/wave_tb_bridge.jpg)

---

## 6. Thực nghiệm Phần cứng trên Kit FPGA Arty A7-35T & Đo kiểm ILA

Bên cạnh kiểm chứng bằng mô phỏng, thiết kế đã được tổng hợp Bitstream, nạp trực tiếp xuống bo mạch **Digilent Arty A7-35T (`xc7a35ticsg324-1L`)** ở xung nhịp thực tế **`100 MHz`** và đo kiểm dạng sóng nội chip bằng lõi **Vivado ILA (Integrated Logic Analyzer)**.

### 6.1. Sơ đồ tích hợp Block Design với khối phân tích logic `ILA`
Khối RTL `uart_spi_bridge_top` được kết nối với lõi `ila_0` (chế độ `Native`, `8 Probes`, bộ đệm mẫu `16384` chu kỳ clock) để thu thập đồng thời cả 6 đường tín hiệu vật lý ngoài chân chip lẫn 2 bus dữ liệu 8-bit giải mã bên trong (`dbg_rx_data[7:0]` và `dbg_spi_rx_data[7:0]`):

![Sơ đồ Block Design tích hợp ILA trên Vivado](docs/images/bd_ila_design.jpg)

### 6.2. Bảng gán chân vật lý trên Kit Arty A7-35T & Đấu nối Loopback
Trên cổng **Pmod JA** của kit, chân phát **`JA2 (MOSI)`** được nối vòng vật lý trực tiếp sang chân thu **`JA3 (MISO)`** bằng dây Jumper ngoài bo mạch; máy tính giao tiếp qua cổng COM ảo (`115200 bps, 8N1`) trên cáp Micro-USB:

| Tín hiệu cổng ngoài | Chân FPGA (Artix-7) | Ngoại vi trên Kit Arty A7-35T | Chức năng kiểm thử |
|---|---|---|---|
| `clk_0` | `E3` | Dao động thạch anh `100 MHz` | Xung nhịp hệ thống cho Bridge và ILA |
| `rst_0` | `D9` | Nút nhấn `BTN0` (Active-High) | Reset đồng bộ toàn hệ thống |
| `uart_rx_0` | `A9` | USB-UART FT2232HQ (`txd_in`) | Nhận khung nối tiếp `115200 bps` từ Tera Term |
| `uart_tx_0` | `D10` | USB-UART FT2232HQ (`rxd_out`) | Phát khung phản hồi `115200 bps` về Tera Term |
| `spi_cs_n_0` | `G13` | Cổng `Pmod JA` – Chân `1` (`JA1`) | Chọn chip SPI (đặt Trigger sườn xuống `1 → 0`) |
| `spi_mosi_0` | `B11` | Cổng `Pmod JA` – Chân `2` (`JA2`) | Phát dữ liệu SPI (nối Jumper sang `JA3`) |
| `spi_miso_0` | `A11` | Cổng `Pmod JA` – Chân `3` (`JA3`) | Thu dữ liệu SPI vật lý từ `JA2` |
| `spi_sclk_0` | `D12` | Cổng `Pmod JA` – Chân `4` (`JA4`) | Xung đồng hồ SPI Mode 0 (`3.125 MHz`) |
| `frame_err_0` | `H5` | Đèn LED đơn `LD4` | Cảnh báo lỗi khung truyền UART |

### 6.3. Kết quả bắt dạng sóng thời gian thực trên `hw_ila_1` & `Tera Term`

* **Kịch bản 1 — Truyền ký tự `'A'` (mã ASCII `0x41`):**
  Khi gõ phím `'A'` trên Tera Term (`COM8`), khối `uart_rx` giải mã chính xác `dbg_rx_data = 41`. Ngay tại điểm Trigger `T` (`spi_cs_n_0` hạ xuống `0`), khối `spi_master` phát chùm 8 xung `spi_sclk_0` đẩy chuỗi bit `0100_0001` ra chân vật lý `spi_mosi_0`, đi qua dây Jumper trên Pmod `JA` vào `spi_miso_0`, chốt chính xác `dbg_spi_rx_data = 41` và phát khung `uart_tx_0` trả lại chữ **`A`** lên màn hình Tera Term:

![Kết quả bắt sóng ILA thực tế với ký tự A (0x41)](docs/images/ila_test_char_A.jpg)

* **Kịch bản 2 — Truyền tiếp ký tự `'B'` (mã ASCII `0x42`):**
  Khi gửi tiếp phím `'B'` (`0x42`), tại vạch đỏ Trigger `T` cả hai thanh ghi `dbg_rx_data[7:0]` và `dbg_spi_rx_data[7:0]` trên phần cứng đều chuyển trạng thái đồng bộ từ `41 → 42`, hai đường vật lý `spi_mosi_0` và `spi_miso_0` bám trùng khít nhau, và Tera Term hiển thị chuỗi phản hồi **`AB`**:

![Kết quả bắt sóng ILA thực tế với ký tự B (0x42)](docs/images/ila_test_char_B.jpg)

### 6.4. Video Demo Kiểm thử Thực tế trên Kit
* 🎬 **Link xem video demo hoạt động thực tế trên Kit Arty A7-35T:**
  👉 **[https://drive.google.com/file/d/1vBvpefkVVmPKoxZoOTwfW68CEUYHUcIx/view?usp=drive_link]()**

---

## 7. Hướng dẫn chạy mô phỏng & tái tạo Block Design trên Vivado

### A. Chạy mô phỏng kiểm chứng tự động (XSim)
1. Mở **Vivado** → chọn **Create Project** → chọn **RTL Project** (`Target language: VHDL`).
2. **Add Design Sources:** thêm toàn bộ 5 file `.vhd` trong thư mục `rtl/`.
3. **Add Simulation Sources:** thêm toàn bộ 4 file `.vhd` trong thư mục `sim/`.
4. Trong cây **Simulation Sources → sim_1**, chuột phải vào bài test muốn chạy (`tb_uart`, `tb_spi` hoặc `tb_bridge`) → chọn **Set as Top**.
5. Nhấn **Run Simulation → Run Behavioral Simulation**, sau đó bấm phím **`F3` (Run All)** để xem kết quả `PASS` tại cửa sổ **Tcl Console**.

### B. Tái tạo sơ đồ Block Design + ILA nạp lên Kit Arty A7-35T
1. Trong project Vivado đã thêm 5 file `rtl/` (chọn board **Digilent Arty A7-35T**), mở cửa sổ **Tcl Console** và chạy:
   ```tcl
   source bd/design_1.tcl
   ```
2. Thêm file ràng buộc chân `.xdc` theo bảng ở mục **6.2**, đặt `design_1_wrapper` làm **Top**, chạy **Generate Bitstream** và nạp xuống kit qua **Open Hardware Manager**.
