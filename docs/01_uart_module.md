# 01. Tài liệu Khối Giao tiếp UART (`uart_rx` & `uart_tx`)

[← Quay lại Trang chủ](../README.md)

* **Mã nguồn RTL:** [../rtl/uart_rx.vhd](../rtl/uart_rx.vhd) | [../rtl/uart_tx.vhd](../rtl/uart_tx.vhd)
* **Testbench kiểm chứng:** [../sim/tb_uart.vhd](../sim/tb_uart.vhd)

---

## 1. Chức năng & Định dạng khung truyền

Hai khối `uart_rx` và `uart_tx` thực hiện giao tiếp nối tiếp bất đồng bộ theo định dạng chuẩn **8N1**:
* **Trạng thái nghỉ (Idle):** Đường truyền ở mức cao (`'1'`).
* **Start bit (1 bit):** Hạ xuống mức thấp (`'0'`).
* **Data bits (8 bit):** Truyền tuần tự từng bit dữ liệu từ bit có trọng số thấp nhất (**LSB – Bit 0**) đến bit cao nhất (**MSB – Bit 7**).
* **Parity:** Không sử dụng.
* **Stop bit (1 bit):** Đưa đường truyền về mức cao (`'1'`).

### Công thức tính tham số chia tần `CLK_PER_BIT`
Số chu kỳ xung nhịp hệ thống cho mỗi bit truyền được xác định bởi:

$$\text{CLK\\_PER\\_BIT} = \text{round}\left(\frac{f_{\text{CLK}}}{\text{Baudrate}}\right)$$

| Tần số `f_CLK` | Tốc độ Baud mục tiêu | Giá trị `CLK_PER_BIT` | Sai số Baudrate |
|---|---|---|---|
| `100 MHz` (Arty A7-35T) | `115200 bps` | **`868`** | `0.006 %` |
| `100 MHz` (Arty A7-35T) | `9600 bps` | **`10417`** | `0.003 %` |
| `10 MHz` (Mô phỏng nhanh) | `115200 bps` | **`87`** | `0.22 %` |

---

## 2. Thiết kế khối Thu UART (`uart_rx.vhd`)

### 2.1. Bảng mô tả Generic & Port

| Tên | Loại | Chiều | Độ rộng | Mô tả |
|---|---|---|---|---|
| `CLK_PER_BIT` | Generic | — | `positive` | Số chu kỳ `clk` trên 1 bit UART (mặc định `868`) |
| `clk` | Port | `in` | 1 bit | Xung nhịp hệ thống |
| `rst` | Port | `in` | 1 bit | Reset tích cực mức cao (`'1'`) |
| `rx` | Port | `in` | 1 bit | Đường nhận dữ liệu nối tiếp từ bên ngoài |
| `data_out` | Port | `out` | 8 bit | Byte dữ liệu 8-bit thu được sau khi kiểm tra Stop bit hợp lệ |
| `done` | Port | `out` | 1 bit | Xung báo hoàn tất thu 1 byte hợp lệ (rộng 1 chu kỳ `clk`) |
| `frame_err` | Port | `out` | 1 bit | Xung cảnh báo lỗi khung truyền khi Stop bit không ở mức `'1'` |

### 2.2. Nguyên lý hoạt động & Máy trạng thái (FSM)

1. **Mạch đồng bộ chống siêu ổn định (2-FF CDC Synchronizer):**
   Tín hiệu `rx` từ bên ngoài đi vào FPGA là bất đồng bộ nên được đưa qua chuỗi thanh ghi dịch `rx_meta → rx_sync → rx_prev`. Việc phát hiện bắt đầu khung dựa trên cạnh xuống đã đồng bộ (`rx_prev = '1'` và `rx_sync = '0'`).
2. **Lưu đồ thuật toán máy trạng thái 4 bước (`IDLE`, `START`, `DATA`, `STOP`):**

![Lưu đồ thuật toán khối thu UART](images/fsm_uart_rx.png)

* **Lọc nhiễu gai ở `START`:** Sau khi phát hiện cạnh xuống, bộ đếm chờ đúng nửa chu kỳ bit (`(CLK_PER_BIT - 1) / 2`) để dời điểm lấy mẫu vào **chính giữa độ rộng bit**. Nếu tại đây đường dây đã quay lại `'1'`, mạch kết luận đó chỉ là xung nhiễu ngắn (Glitch) và quay về `IDLE`.
* **Thu dữ liệu LSB-first ở `DATA`:** Cứ sau mỗi `CLK_PER_BIT` chu kỳ, bit `rx_sync` được dịch từ trái sang phải vào `rx_shift <= rx_sync & rx_shift(7 downto 1)`. Sau 8 lần dịch, bit đến đầu tiên nằm đúng ở `rx_shift(0)` (LSB) và bit đến cuối cùng nằm ở `rx_shift(7)` (MSB).
* **Kiểm tra khung ở `STOP`:** Nếu tại giữa Stop bit mà `rx_sync = '1'`, dữ liệu mới được chốt ra `data_out` kèm xung `done = '1'`; ngược lại mạch bật cờ `frame_err = '1'` và loại bỏ byte lỗi.

---

## 3. Thiết kế khối Phát UART (`uart_tx.vhd`)

### 3.1. Bảng mô tả Generic & Port

| Tên | Loại | Chiều | Độ rộng | Mô tả |
|---|---|---|---|---|
| `CLK_PER_BIT` | Generic | — | `positive` | Số chu kỳ `clk` trên 1 bit UART (mặc định `868`) |
| `clk` | Port | `in` | 1 bit | Xung nhịp hệ thống |
| `rst` | Port | `in` | 1 bit | Reset tích cực mức cao (`'1'`) |
| `start` | Port | `in` | 1 bit | Xung kích hoạt bắt đầu phát 1 byte (khi `busy = '0'`) |
| `data_in` | Port | `in` | 8 bit | Byte dữ liệu 8-bit cần phát |
| `tx` | Port | `out` | 1 bit | Đường phát dữ liệu nối tiếp (mức nghỉ `'1'`) |
| `busy` | Port | `out` | 1 bit | Cờ báo bộ phát đang bận (`'1'` suốt 10 chu kỳ bit) |

### 3.2. Lưu đồ thuật toán & Nguyên lý hoạt động

![Lưu đồ thuật toán khối phát UART](images/fsm_uart_tx.png)

* Khi đang rảnh (`busy = '0'`) và nhận xung `start = '1'`:
  * Nạp thanh ghi dịch 9-bit `tx_shift <= '1' & data_in` (ghép sẵn Stop bit `'1'` ở MSB và 8 bit dữ liệu ở dưới).
  * Hạ ngay chân `tx <= '0'` để phát **Start bit**, đồng thời dựng cờ `busy <= '1'`.
* Cứ hết mỗi `CLK_PER_BIT` chu kỳ, mạch đẩy `tx_shift(0)` ra chân `tx` và dịch phải `tx_shift <= '1' & tx_shift(8 downto 1)`, tăng `bit_index` từ `0` đến `9` (đảm bảo cả Start bit, 8 Data bits và Stop bit đều giữ đủ độ rộng `CLK_PER_BIT` chu kỳ clock trước khi hạ `busy <= '0'`).

---

## 4. Kiểm chứng đơn vị (`sim/tb_uart.vhd`)

### 4.1. Kịch bản kiểm thử tự động
Testbench nối vòng ngõ ra của `uart_tx` vào ngõ vào của `uart_rx` thông qua cổng AND (`rx_line <= tx and tb_line`) để thực hiện 3 bài kiểm tra liên tiếp:
1. **Truyền nối tiếp liên tục 8 byte (Back-to-back Loopback):** Gửi sát nhau 8 giá trị biên và bất đối xứng (`0x00, 0xFF, 0x12, 0x13, 0x80, 0x01, 0xC1, 0x3C`) ngay khi `busy` vừa về `'0'`. Kiểm tra `rx_count = 8` và mảng dữ liệu thu được khớp 100%.
2. **Kiểm tra lọc gai nhiễu Start bit (Glitch Rejection):** Kéo `tb_line` xuống `'0'` trong `1000 ns` (`10` chu kỳ clock, nhỏ hơn nhiều so với nửa bit `43` chu kỳ clock) → xác nhận `uart_rx` bỏ qua nhiễu, không tăng `rx_count`.
3. **Kiểm tra phát hiện lỗi khung (Framing Error):** Trực tiếp phát khung `0x5A` nhưng cố tình gán **Stop bit = `'0'`** → xác nhận cờ `frame_err` bật lên `'1'` (`ferr_count = 1`) và dữ liệu lỗi không được chốt ra (`rx_count` không đổi).

### 4.2. Kết quả Waveform & Log mô phỏng
![Waveform tb_uart](images/wave_tb_uart.jpg)

```text
Note: PASS: tb_uart
```
