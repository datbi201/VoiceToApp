# Bàn giao: VoiceToApp

Cập nhật: 17/12/2026

## Trạng thái hiện tại
- **Rev mới nhất: 6.0**, file thống nhất: `VoiceToApp_Rev6.0.ahk` (hỗ trợ cả 4 ứng dụng B: `Agy`, `Claude`, `Gemini`, `GPT`). Bốn launcher `run_voicetoapp*.bat` ở thư mục gốc truyền tham số tương ứng vào `VoiceToApp_Rev6.0.ahk`, và có thể đổi ứng dụng B trực tiếp qua menu khay hệ thống (**Ứng dụng B**).
- **Những nâng cấp chính ở Rev6.0**:
  - **An toàn & sửa lỗi**: Bảo toàn clipboard gốc (`ClipboardAll`) và khôi phục sau khi dán xong (hoặc khi hủy); so sánh cửa sổ B theo `HWND` thay vì tên tiến trình (dùng được nút mic nổi trên các cửa sổ Chrome/Edge khác khi B là Gemini/GPT trên trình duyệt); ghi log đầy đủ mọi nhánh lỗi trong `ToggleCore`; thêm mục **Đặt lại trạng thái (hủy ghi âm)** trên khay và menu chuột phải nút mic; cảnh báo xác nhận nếu copy > 15.000 ký tự.
  - **Đọc chữ không kích hoạt `Ctrl+C` kép (tránh xung đột STranslate)**: Khi chạy audit end-to-end trên máy thật phát hiện `STranslate` bắt sự kiện `Ctrl+C` lặp 2 lần trong vòng lặp polling và cướp focus khỏi B. Rev6.0 chuyển sang ưu tiên đọc text trực tiếp qua UIA (`ValuePattern` / `TextPattern`), dự phòng dùng `Ctrl+Insert` (và `Ctrl+C` giãn > 560 ms).
  - **Profile đa màn hình / đa máy**: Tự động lưu tọa độ theo từng cấu hình màn hình (`B_<COMPUTERNAME>_<res>@<dpi>...`), tự di chuyển dữ liệu `[B]` cũ từ Rev5.9 nếu còn nằm trong màn hình hiện tại. Hỗ trợ 3 lần `WinMove` khi chuyển giữa các màn hình khác DPI.
  - **Ghim cửa sổ B & tối ưu nút mic nổi**: Chọn/ghim đúng cửa sổ B khi mở nhiều cửa sổ cùng lúc; nút mic nổi tự co giãn theo DPI từng màn hình, có tuỳ chọn neo ở góc phải trên ô nhập và menu chuột phải; file `.ico` khay chỉ vẽ lại khi chưa có.
- **Kiểm tra Rev6.0**:
  - `template\generate.py`: kiểm tra trùng tên đạt.
  - `AutoHotkey64.exe /ErrorStdOut /validate`: đạt (`exit 0`).
  - Bộ test tự động end-to-end trên môi trường cô lập (30/30 bài thử đạt): phân tích tham số, chuyển đổi app, di chuyển profile cũ/ngoài màn hình, tạm dừng/tiếp tục khay, bảo toàn clipboard, đọc UIA trên `MockWinB` và dán sang `MockWinA`, không làm bật `STranslate`.
- **Dọn dẹp đã làm**:
  - Sao lưu 4 file Rev5.9 sang `03_ONEDRIVE_BACKUP\revisions`.
  - Xóa 4 file bản sao trùng lặp (`- Home4k.ahk`, `- Copy.ahk`), `VoiceToApp.example.ini`, và các file thừa đời v4/v5.2 (`commit_rev52.*`, `VoiceToApp.ini`, `VoiceToApp.log` ngoài `%LOCALAPPDATA%`). Giữ nguyên `02_LOCAL_RUNTIME` theo quy tắc.
  - Cập nhật `commit_rev.ps1` để nhận dạng đúng `VoiceToApp*_Rev*.ahk`.

## Việc người dùng cần thử thực tế
1. Chạy `run_voicetoapp.bat` (hoặc launcher bạn hay dùng): kiểm tra script tự nhận lại tọa độ Rev5.9 cũ cho `Agy` (hoặc `Gemini`, `GPT`), bật/dừng ghi âm thử một câu và kiểm tra clipboard cũ được giữ nguyên.
2. Thử chuyển ứng dụng B ngay từ menu khay hệ thống (**Ứng dụng B > Claude / Gemini / GPT / Agy**).
3. Nếu bật lại nút mic nổi trong **Cài đặt > Nút mic nổi**: thử trên Zalo, Telegram, Messenger, Word và trên cửa sổ Chrome khác khi B đang là Gemini/GPT trên Chrome.
4. Khi đổi sang máy 2 màn hình công ty hoặc máy 4K ở nhà: cài tọa độ 1 lần cho mỗi cấu hình, sau đó kiểm tra lại xem đổi qua lại giữa các màn có tự nhận đúng profile không.
5. Nếu dùng đa cửa sổ (ví dụ 2 cửa sổ Antigravity), thử chức năng **Chọn cửa sổ ... mục tiêu...**.

## Ghi chú quy tắc
- Sau Rev6.0 là **Rev6.1**, 6.2... (số nguyên sau dấu chấm).
- Nếu chưa cài AutoHotkey v2 vào Startup, tạo shortcut trỏ tới `run_voicetoapp.bat` (không để file `.lnk` trong repo).
