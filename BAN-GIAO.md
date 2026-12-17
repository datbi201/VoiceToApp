# Bàn giao: VoiceToApp

Cập nhật: 17/12/2026

## Trạng thái hiện tại
- **Rev mới nhất: 6.2**, file thống nhất: `VoiceToApp_Rev6.2.ahk` (hỗ trợ cả 4 ứng dụng B: `Agy`, `Claude`, `Gemini`, `GPT`). Bốn launcher `run_voicetoapp*.bat` ở thư mục gốc truyền tham số tương ứng vào `VoiceToApp_Rev6.2.ahk`.
- **Điểm mới ở Rev6.2**:
  - **Sửa nhận diện ô chat Zalo bản mới**: Nhật ký `Agy.log` cho thấy Zalo bản mới trả về `uia=50026 (Group)`, `aria=group`, `value=0`, `text=1` (`TextPattern`) thay vì `value=1` (`ValuePattern`) như trước. Rev6.2 kiểm tra thêm thuộc tính `IsReadOnly` (`40015`) qua `UiaTextIsReadOnly`, lưu thêm con trỏ lúc bấm `clickShape`, và chấp nhận `Group/Custom/Pane` có `TextPattern` ghi được (`textRo=0` hoặc `textRo=""` kèm con trỏ `IBeam`).
  - **Tiếng Việt có dấu toàn bộ giao diện**: Chuyển toàn bộ nhãn, nút bấm, menu khay, menu chuột phải nút mic, thông báo `ToolTip`/`MsgBox` sang tiếng Việt có dấu (file giữ UTF-8 BOM để AutoHotkey v2 hiển thị chuẩn).
  - **Kiểm tra Rev6.2**: `generate.py` đạt, `/validate` đạt, kiểm tra UTF-8 BOM và quét sót chuỗi không dấu đạt, bộ test tự động end-to-end đạt **42/42** bài thử (bao gồm 6 tình huống phân loại Zalo `50026`).
- **Điểm mới ở Rev6.1**:
  - **Chế độ điều khiển bằng phím tắt (`ControlMode = hotkey`)** cấu hình riêng cho từng app B trong **Cài đặt > Vị trí nút**: gửi phím tắt gốc của app B (với `Agy` điền sẵn `Ctrl+M` bật/tắt mic, `Ctrl+L` focus ô nhập khi cần) thay vì bấm tọa độ và không tự `WinMove` cửa sổ B. Trước khi gửi `Ctrl+L`, script kiểm tra bằng UIA nếu focus đã ở ô nhập thì bỏ qua để tránh trích dẫn nhầm đoạn đang chọn. Lưu ý: trên một số gói Antigravity, `Ctrl+M` hoạt động kiểu nhấn-giữ khi nói; nếu gặp trường hợp đó thì giữ chế độ tọa độ.
  - **Tùy chọn `AutoLayout`** trong Cài đặt > Vị trí nút để bật/tắt việc tự đưa cửa sổ B về vị trí đã lưu khi dùng chế độ tọa độ.
  - **Kiểm tra Rev6.1**: `generate.py` đạt, `/validate` đạt, và bộ test tự động end-to-end đạt **36/36** bài thử (bao gồm cả Chế độ tọa độ lẫn Chế độ phím tắt `^m`/`^l`).
- **Tóm tắt Rev6.0**: Gộp 4 bản thành 1 script thống nhất; profile tọa độ tự động theo cấu hình màn hình (`DisplaySig`); ghim cửa sổ B (`SelectBWindow`); bảo toàn clipboard gốc (`ClipboardAll`); so sánh B theo `HWND`; đọc chữ ưu tiên UIA (`ValuePattern`/`TextPattern`) + dự phòng `Ctrl+Insert` (tránh `STranslate` bắt `Ctrl+C` kép); nút mic nổi theo DPI màn hình + menu chuột phải.

## Việc người dùng cần thử thực tế
1. Chạy `run_voicetoapp.bat` và thử bật chế độ **Dùng phím tắt của app (`Ctrl+M` / `Ctrl+L`)** cho `Agy` trong **Cài đặt > Vị trí nút** để xác nhận trên gói tài khoản Antigravity của bạn `Ctrl+M` là bấm-nhả (toggle) hay nhấn-giữ. Nếu chạy tốt, bạn không cần cài tọa độ hay bị `WinMove` cửa sổ `Agy` nữa.
2. Thử chuyển ứng dụng B ngay từ menu khay hệ thống (**Ứng dụng B > Claude / Gemini / GPT / Agy**).
3. Thử bấm vào ô nhập chat chính của **Zalo** để xác nhận nút mic nổi hiện lại đúng chỗ và kiểm tra toàn bộ giao diện Cài đặt / menu khay hiển thị tiếng Việt có dấu bình thường.
4. Khi đổi sang máy 2 màn hình công ty hoặc máy 4K ở nhà: cài tọa độ 1 lần cho mỗi cấu hình, sau đó kiểm tra lại xem đổi qua lại giữa các màn có tự nhận đúng profile không.
5. Nếu dùng đa cửa sổ (ví dụ 2 cửa sổ Antigravity), thử chức năng **Chọn cửa sổ ... mục tiêu...**.

## Ghi chú quy tắc
- Sau Rev6.2 là **Rev6.3**, 6.4... (số nguyên sau dấu chấm).
- Nếu chưa cài AutoHotkey v2 vào Startup, tạo shortcut trỏ tới `run_voicetoapp.bat` (không để file `.lnk` trong repo).
