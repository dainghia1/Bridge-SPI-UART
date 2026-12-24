# 02. Tài liệu Khối Chủ SPI (`spi_master`)

[← Quay lại Trang chủ](../README.md)

* **Mã nguồn RTL:** [../rtl/spi_master.vhd](../rtl/spi_master.vhd)
* **Mô hình Slave & Testbench:** [../sim/spi_slave_model.vhd](../sim/spi_slave_model.vhd) | [../sim/tb_spi.vhd](../sim/tb_spi.vhd)

---

## 1. Chức năng & Chuẩn giao tiếp SPI Mode 0

Khối `spi_master` đóng vai trò thiết bị chủ điều khiển đường truyền nối tiếp đồng bộ 4 dây chuẩn **SPI Mode 0 (`CPOL = 0`, `CPHA = 0`)**, truyền dữ liệu song công toàn phần (**Full-Duplex**) khung **8-bit, MSB-first**:
* **`CPOL = 0` (Clock Polarity):** Xung đồng hồ `sclk` luôn giữ ở mức thấp (`'0'`) khi nghỉ.
* **`CPHA = 0` (Clock Phase):** Dữ liệu trên `mosi` và `miso` được **lấy mẫu tại các sườn lên** (`0 → 1`) của `sclk` và **thay đổi/dịch bit tại các sườn xuống** (`1 → 0`) của `sclk`. Bit trọng số cao nhất (`Bit 7 – MSB`) được đặt sẵn lên đường dây ngay khi chân chọn chip `cs_n` hạ xuống `'0'`.

### Công thức tính tần số xung nhịp `SCLK`
Mỗi nửa chu kỳ `sclk` kéo dài đúng `CLK_DIV` chu kỳ xung nhịp hệ thống:

$$f_{\text{SCLK}} = \frac{f_{\text{CLK}}}{2 \times \text{CLK\\_DIV}}$$

| Tần số `f_CLK` | Giá trị `CLK_DIV` | Tần số `f_SCLK` tạo ra | Thời gian truyền 1 byte |
|---|---|---|---|
| `100 MHz` | `16` (mặc định RTL) | **`3.125 MHz`** | `~2.72 µs` |
| `100 MHz` | `4` (trong `tb_spi`) | **`12.50 MHz`** | `~0.68 µs` |
| `10 MHz` | `4` (trong `tb_bridge`) | **`1.25 MHz`** | `~6.80 µs` |

---

## 2. Bảng mô tả Generic & Port (`spi_master.vhd`)

| Tên | Loại | Chiều | Độ rộng | Mô tả |
|---|---|---|---|---|
| `CLK_DIV` | Generic | — | `positive` | Số chu kỳ `clk` cho mỗi nửa chu kỳ `sclk` (mặc định `16`) |
| `clk` | Port | `in` | 1 bit | Xung nhịp hệ thống |
| `rst` | Port | `in` | 1 bit | Reset tích cực mức cao (`'1'`) |
| `start` | Port | `in` | 1 bit | Xung kích hoạt bắt đầu phiên truyền/nhận 8-bit |
| `mosi_data_in` | Port | `in` | 8 bit | Byte dữ liệu cần phát từ Master sang Slave |
| `miso_data_out` | Port | `out` | 8 bit | Byte dữ liệu Master thu về được từ Slave sau phiên truyền |
| `done` | Port | `out` | 1 bit | Xung báo hoàn tất phiên truyền 1 byte (rộng 1 chu kỳ `clk`) |
| `busy` | Port | `out` | 1 bit | Cờ báo khối SPI đang bận (`'0'` khi ở `IDLE`, `'1'` khi đang truyền) |
| `sclk` | Port | `out` | 1 bit | Xung đồng hồ SPI cấp cho Slave |
| `mosi` | Port | `out` | 1 bit | Đường dữ liệu *Master Out – Slave In* |
| `miso` | Port | `in` | 1 bit | Đường dữ liệu *Master In – Slave Out* |
| `cs_n` | Port | `out` | 1 bit | Chân chọn chip tích cực mức thấp (`'0'` khi truyền, `'1'` khi nghỉ) |

---

## 3. Lưu đồ thuật toán (FSM) & Nguyên lý định thời

![Lưu đồ thuật toán khối chủ SPI](images/fsm_spi_master.png)

1. **Trạng thái `IDLE`:** Giữ `sclk = '0'`, `cs_n = '1'`. Ngay khi nhận xung `start = '1'`, mạch nạp `shift_tx <= mosi_data_in`, đẩy ngay bit cao nhất `mosi_data_in(7)` ra chân `mosi` và kéo `cs_n <= '0'` để đảm bảo thời gian thiết lập (Setup Time) đủ `CLK_DIV` chu kỳ trước sườn lên đầu tiên của `sclk`.
2. **Trạng thái `TRANSFER`:** Bộ chia `div_count` đếm từ `0` đến `CLK_DIV - 1` rồi đảo trạng thái thanh ghi `s_sclk` (tạo xung đồng hồ sạch hoàn toàn không có gai nhiễu Glitch):
   * **Tại sườn lên `sclk` (`s_sclk` từ `'0' → '1'`):** Lấy mẫu chân `miso` dịch trái vào `shift_rx <= shift_rx(6 downto 0) & miso`.
   * **Tại sườn xuống `sclk` (`s_sclk` từ `'1' → '0'`):** Đẩy bit kế tiếp `shift_tx(6)` ra `mosi` và dịch trái `shift_tx`. Khi hoàn tất sườn xuống thứ 8 (`bit_cnt = 7`), chuyển sang `HOLD`.
3. **Trạng thái `HOLD`:** Giữ `cs_n = '0'` và `sclk = '0'` thêm đúng `CLK_DIV` chu kỳ (nửa chu kỳ `sclk`) để đảm bảo thời gian giữ chân chọn chip (CS Hold Time) cho thiết bị ngoại vi, sau đó nâng `cs_n <= '1'`, xuất byte thu được ra `miso_data_out <= shift_rx` và bật cờ `done <= '1'`.

---

## 4. Kiểm chứng đơn vị (`sim/tb_spi.vhd`)

### 4.1. Kịch bản kiểm thử với `spi_slave_model`
* Khối `spi_master` được nối trực tiếp với mô hình ngoại vi [spi_slave_model.vhd](../sim/spi_slave_model.vhd) (tự động đưa `miso` về trở kháng cao `'Z'` khi `cs_n = '1'`, phát dữ liệu MSB-first khi `cs_n = '0'` và lấy mẫu `mosi` ở sườn lên `sclk`).
* Testbench truyền liên tiếp **8 cặp byte không đối xứng gương (Non-Bit-Palindromes)**:
  * Master phát (`MASTER_VEC`): `0x12, 0x13, 0x80, 0x01, 0x00, 0xFF, 0x6B, 0xE7`
  * Slave phát (`SLAVE_VEC`): `0xC1, 0x83, 0x01, 0x80, 0xFF, 0x00, 0xD2, 0x18`
* Việc chọn các byte không đối xứng gương (đọc xuôi khác đọc ngược, ví dụ `0x12 = 0001_0010` và `0xC1 = 1100_0001`) giúp phát hiện tức thì mọi lỗi ngược thứ tự MSB/LSB hoặc lệch pha lấy mẫu 1 cạnh xung nhịp.

### 4.2. Kết quả Waveform & Log mô phỏng
![Waveform tb_spi](images/wave_tb_spi.jpg)

```text
Note: PASS: tb_spi
```
