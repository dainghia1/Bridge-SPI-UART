# 03. Tài liệu Khối Cầu nối FSM & Hệ thống (`uart_to_spi_bridge` & `uart_spi_bridge_top`)

[← Quay lại Trang chủ](../README.md)

* **Mã nguồn RTL:** [../rtl/uart_to_spi_bridge.vhd](../rtl/uart_to_spi_bridge.vhd) | [../rtl/uart_spi_bridge_top.vhd](../rtl/uart_spi_bridge_top.vhd)
* **Testbench kiểm chứng hệ thống:** [../sim/tb_bridge.vhd](../sim/tb_bridge.vhd)

---

## 1. Khối Điều phối Cầu nối (`uart_to_spi_bridge.vhd`)

### 1.1. Vai trò & Bảng mô tả chân tín hiệu
Khối `uart_to_spi_bridge` là máy trạng thái trung tâm đứng giữa `uart_rx`, `spi_master` và `uart_tx`, đảm nhiệm việc chuyển giao dữ liệu an toàn giữa hai miền tốc độ truyền khác nhau.

| Nhóm giao tiếp | Tên chân | Chiều | Độ rộng | Mô tả |
|---|---|---|---|---|
| **Hệ thống** | `clk`, `rst` | `in` | 1 bit | Xung nhịp hệ thống và Reset đồng bộ mức cao |
| **Phía `uart_rx`** | `uart_done` | `in` | 1 bit | Báo có 1 byte mới hợp lệ vừa thu xong từ UART |
| | `uart_data` | `in` | 8 bit | Byte dữ liệu 8-bit nhận từ `uart_rx` |
| **Phía `spi_master`** | `spi_start` | `out` | 1 bit | Xung kích hoạt `spi_master` bắt đầu phiên truyền 8-bit |
| | `spi_tx_data` | `out` | 8 bit | Byte dữ liệu cần phát ra chân `MOSI` |
| | `spi_done` | `in` | 1 bit | Báo `spi_master` đã hoàn tất phiên trao đổi 8-bit |
| | `spi_rx_data` | `in` | 8 bit | Byte phản hồi thu về từ chân `MISO` |
| **Phía `uart_tx`** | `tx_start` | `out` | 1 bit | Xung kích hoạt `uart_tx` phát byte phản hồi về PC |
| | `tx_data` | `out` | 8 bit | Byte dữ liệu nạp cho `uart_tx` |
| | `tx_busy` | `in` | 1 bit | Cờ báo `uart_tx` đang bận phát khung trước đó |

### 1.2. Lưu đồ thuật toán 3 bước (Bridge FSM)

![Lưu đồ thuật toán khối cầu nối Bridge](images/fsm_bridge.png)

* **`IDLE`:** Chờ cờ `uart_done = '1'`. Ngay khi có byte mới từ UART, chốt dữ liệu sang `spi_tx_data`, phát xung `spi_start = '1'` trong 1 chu kỳ clock rồi chuyển sang `WAIT_SPI`.
* **`WAIT_SPI`:** Đợi khối `spi_master` dịch xong 8 bit trên đường SPI (`spi_done = '1'`), chốt byte thu được từ `MISO` (`spi_rx_data`) vào thanh ghi `tx_data` rồi chuyển sang `SEND_UART`.
* **`SEND_UART`:** Kiểm tra cờ `tx_busy` của khối `uart_tx`. Khi bộ phát UART rảnh (`tx_busy = '0'`), phát xung `tx_start = '1'` để bắt đầu truyền khung phản hồi về PC và lập tức quay về `IDLE` sẵn sàng đón byte UART tiếp theo.

---

## 2. Khối Đỉnh Hệ thống (`uart_spi_bridge_top.vhd`)

### 2.1. Bảng chân giao tiếp ngoài cùng (Top-Level Ports)

| Tên | Loại | Chiều | Mô tả |
|---|---|---|---|
| `CLK_PER_BIT` | Generic | — | Hệ số chia Baudrate UART (mặc định `868` cho `115200 bps` @ `100 MHz`) |
| `SPI_CLK_DIV` | Generic | — | Hệ số chia tần SPI (mặc định `16` cho `3.125 MHz` @ `100 MHz`) |
| `clk` | Port | `in` | Xung nhịp hệ thống |
| `rst` | Port | `in` | Tín hiệu Reset ngoài tích cực mức cao |
| `uart_rx` | Port | `in` | Chân nhận dữ liệu nối tiếp UART từ PC |
| `uart_tx` | Port | `out` | Chân phát dữ liệu nối tiếp UART về PC |
| `spi_sclk` | Port | `out` | Xung đồng hồ SPI Mode 0 |
| `spi_mosi` | Port | `out` | Chân dữ liệu *Master Out – Slave In* |
| `spi_miso` | Port | `in` | Chân dữ liệu *Master In – Slave Out* |
| `spi_cs_n` | Port | `out` | Chân chọn chip SPI Slave (tích cực mức thấp `'0'`) |
| `frame_err` | Port | `out` | Cờ báo lỗi Stop bit trên đường nhận UART |

### 2.2. Mạch đồng bộ hóa Reset (`rst_sync`)
Tín hiệu `rst` từ nút nhấn bên ngoài được đưa qua thanh ghi dịch 2 bit `rst_sync` theo kỹ thuật **Asynchronous Assert, Synchronous Release**:
* Khi nhấn `rst = '1'`: `rst_i` lên `'1'` ngay lập tức (bất đồng bộ) để đưa toàn mạch về trạng thái an toàn.
* Khi nhả `rst = '0'`: `rst_i` được giữ thêm 2 sườn lên của `clk` rồi mới hạ xuống `'0'` đồng bộ, giúp tất cả Flip-Flop trong 4 khối con thoát Reset tại cùng một chu kỳ clock, tránh lỗi vi phạm thời gian *Recovery/Removal*.

---

## 3. Phân tích Hoạt động Gối đầu (Pipelined Streaming)

Nhờ tốc độ truyền của giao thức SPI nhanh hơn nhiều so với khung truyền UART 10-bit, hệ thống có khả năng **xử lý gối đầu liên tục chuỗi nhiều byte sát nhau mà không bị mất dữ liệu**:

![Giản đồ thời gian hoạt động gối đầu song song](images/pipeline_timing.png)

* Trong khi `uart_tx` đang bận phát trả byte phản hồi `0xC1` (kéo dài suốt 10 chu kỳ bit UART), khối `uart_to_spi_bridge` đã quay về trạng thái `IDLE` từ rất sớm để chờ đón byte `0x13` đang đi vào `uart_rx`.

---

## 4. Kiểm chứng Tích hợp Toàn hệ thống (`sim/tb_bridge.vhd`)

### 4.1. Kịch bản kiểm chứng 2 chiều
Testbench ghép `uart_spi_bridge_top` với `spi_slave_model` và bơm **8 khung UART nối tiếp nhau không có khoảng nghỉ** (`send_frame` lặp liên tục 8 lần):

| Lượt | Byte PC gửi vào `uart_rx` (`SENT`) | Byte kiểm tra tại SPI Slave (`slave_got`) | Byte SPI Slave trả trên `MISO` (`REPLY`) | Byte PC giải mã trên `uart_tx` (`echoed`) |
|---|---|---|---|---|
| **0** | `0x12` | `0x12` | `0xC1` | `0xC1` |
| **1** | `0x13` | `0x13` | `0x83` | `0x83` |
| **2** | `0x80` | `0x80` | `0x01` | `0x01` |
| **3** | `0x00` | `0x00` | `0xFF` | `0xFF` |
| **4** | `0xFF` | `0xFF` | `0x00` | `0x00` |
| **5** | `0x6B` | `0x6B` | `0xD2` | `0xD2` |
| **6** | `0x01` | `0x01` | `0x80` | `0x80` |
| **7** | `0xE7` | `0xE7` | `0x18` | `0x18` |

### 4.2. Kết quả Waveform & Log mô phỏng
![Waveform tb_bridge](images/wave_tb_bridge.jpg)

```text
Note: PASS: tb_bridge
```
