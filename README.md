# Đọc cảm biến DHT11 qua UART và giám sát thời gian thực trên PC (Arty A7-35T)

**Học phần:** Thực tập cơ sở 2 — Học viện Kỹ thuật Mật mã (Khoa Điện tử Vi mạch)  
**Sinh viên thực hiện:** Phạm Quang Anh — **MSSV:** DT070202 — **Lớp:** L02  
**Giảng viên hướng dẫn:** ThS. Nguyễn Thanh Ngọc  
**Video Demo (Google Drive):** https://drive.google.com/drive/folders/1PPQIDz5ghnr9YVd7av-HO8CmS5oTAc1M?usp=sharing  

---

## 1. Giới thiệu đề tài
Hệ thống thiết kế hoàn toàn bằng **Verilog HDL thuần** (không dùng IP có sẵn hay vi xử lý mềm) trên bo mạch **Digilent Arty A7-35T (`xc7a35ticsg324-1L`)**, xung nhịp hệ thống **100 MHz**. FPGA giao tiếp một dây (1-Wire Single-Bus) đọc dữ liệu từ cảm biến nhiệt độ – độ ẩm **DHT11**, đóng gói khung ASCII 17 ký tự (`SSSSS,TTT,HHH,E\r\n`) và truyền liên tục qua giao tiếp **UART 115200 8N1** lên máy tính. Chương trình giám sát viết bằng Python (`pc/dashboard.py`) đọc dữ liệu thời gian thực, vẽ đồ thị biến thiên, lưu tệp CSV và gửi lệnh điều khiển hai chiều xuống FPGA.

---

## 2. Cấu trúc kho lưu trữ
| Đường dẫn | Mô tả chức năng |
| :--- | :--- |
| `rtl/top.v` | Module điều khiển trung tâm: lịch đọc 2 s / 4 s / 10 s, đánh số mẫu `seq`, nhận lệnh UART và xuất trạng thái LED. |
| `rtl/dht11_reader.v` | Máy trạng thái 8 trạng thái giao tiếp một dây DHT11, tạo xung tick `1 us`, thu 40 bit và kiểm tra checksum. |
| `rtl/bin2bcd.v` | Bộ chuyển đổi số nhị phân 16-bit sang BCD 5 chữ số theo thuật toán Double Dabble. |
| `rtl/frame_tx.v` | Đóng gói khung truyền UART 17 ký tự (`SSSSS,TTT,HHH,E\r\n`). |
| `rtl/uart_tx.v`, `rtl/uart_rx.v` | Bộ truyền/nhận UART 8N1 ở tốc độ 115200 bps (`CLKS_PER_BIT = 868` ở 100 MHz). |
| `constraints/arty.xdc` | Ràng buộc chân vật lý trên bo mạch Digilent Arty A7-35T (`LVCMOS33`). |
| `sim/tb_*.v` | Bộ testbench Verilog mô phỏng đơn vị (`tb_uart_tx`, `tb_bin2bcd`, `tb_dht11_ctrl`, `tb_dht11_reader`) và tích hợp hệ thống (`tb_top`). |
| `pc/dashboard.py` | Phần mềm Python (pySerial + Matplotlib) hiển thị giao diện giám sát, ghi CSV và gửi lệnh xuống FPGA. |
| `images/` | Ảnh sơ đồ RTL, dạng sóng mô phỏng Vivado và kết quả chạy thực tế trên phần cứng. |
| `report/` | Báo cáo PDF và mã nguồn LaTeX của đề tài (`report/latex/`). |

---

## 3. Sơ đồ kết nối chân (`constraints/arty.xdc`)
| Tín hiệu | Chân FPGA | Chuẩn I/O | Mô tả |
| :--- | :--- | :--- | :--- |
| `clk` | `E3` | `LVCMOS33` | Xung nhịp hệ thống `100 MHz` (`create_clock -period 10.00`) |
| `btn0` | `D9` | `LVCMOS33` | Nút nhấn đặt lại đồng bộ (`BTN0`) |
| `dht_data` | `G13` | `LVCMOS33` (`PULLUP true`) | Đường dữ liệu một dây nối cảm biến DHT11 (`Pmod JA1`) |
| `uart_tx_pin` | `D10` | `LVCMOS33` | Đường truyền UART từ FPGA lên PC (cổng COM USB-UART) |
| `uart_rx_pin` | `A9` | `LVCMOS33` | Đường nhận lệnh UART từ PC xuống FPGA |
| `sw[3:0]` | `A8`, `C11`, `C10`, `A10` | `LVCMOS33` | Đặt ngưỡng cảnh báo nhiệt độ (`20 + sw[3:0]` °C) |
| `led[3:0]` | `H5`, `J5`, `T9`, `T10` | `LVCMOS33` | Đọc tốt (`led[0]`), lỗi (`led[1]`), cảnh báo (`led[2]`), đang chạy (`led[3]`) |

---

## 4. Tập lệnh điều khiển qua UART (PC → FPGA)
- `S` / `s`: Tạm dừng hoặc tiếp tục lấy mẫu (`run <= ~run`).
- `R` / `r`: Đặt lại số thứ tự mẫu (`seq <= 0`).
- `1`, `2`, `3`: Chọn chu kỳ lấy mẫu **2 s**, **4 s** hoặc **10 s**.

---

## 5. Kết quả tổng hợp & chạy thực tế
- **Tài nguyên FPGA (Vivado 2022.2 Post-Route):** 245 / 20.800 Slice LUTs (1,18%), 391 / 41.600 Slice Registers (0,94%), 0 BRAM, 0 DSP.
- **Định thời (100 MHz):** `WNS = +3,278 ns` (`fmax ≈ 148,77 MHz`), `WHS = +0,106 ns`, `WPWS = +4,500 ns`, Total On-Chip Power `0,068 W`.

### Hình ảnh minh họa
**1. Sơ đồ RTL Schematic trên Vivado:**  
![RTL Schematic](images/Screenshot%202026-12-23%20021224.png)

**2. Dạng sóng mô phỏng toàn hệ thống (`tb_top.v`):**  
![Simulation Waveform](images/Screenshot%202026-12-23%20022557.png)

**3. Đấu nối phần cứng Arty A7-35T với cảm biến DHT11 (Pmod JA1):**  
![Hardware Wiring](images/1796985683782_184974412990538021_1242895879170645131_74e4e474ce6f1e8ed972d3d983051f5d.jpg)

**4. Giao diện giám sát `dashboard.py` và kiểm thử thực tế trên kit:**  
![Dashboard UI](images/Screenshot%202026-12-11%20173358.png)
![Hardware Run OK](images/1796985683696_184974412990538021_1242895879170645131_375f1c49b9c42a871164c3bee2a439a2.jpg)

---

## 6. Hướng dẫn chạy nhanh
1. **Tổng hợp phần cứng:** Tạo project Vivado cho `xc7a35ticsg324-1L`, thêm toàn bộ tệp trong `rtl/` (`top.v` làm Top Module) và `constraints/arty.xdc`, chạy **Generate Bitstream** rồi nạp xuống bo mạch qua Hardware Manager.
2. **Chạy chương trình giám sát trên PC:**
   ```powershell
   py -m pip install pyserial matplotlib
   py pc/dashboard.py --port COM7
   ```
   *(Hoặc chạy chế độ giả lập không cần kit: `py pc/dashboard.py --demo`)*
