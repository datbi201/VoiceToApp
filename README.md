# VoiceToApp

**Tiếng Việt** | [English](#english)

Script AutoHotkey v2 cho Windows. Bạn nói bằng giọng nói ở ứng dụng AI (**Agy / Antigravity**, **Claude**, **Gemini** hoặc **ChatGPT**), script lấy chữ đã được chỉnh sửa rồi dán vào cửa sổ đang làm việc (Zalo, Telegram, Messenger, Word...) và giữ nguyên clipboard gốc của bạn.

Từ **Rev6.2**, bốn bản được gộp vào một script thống nhất (`VoiceToApp_Rev6.2.ahk`) với giao diện tiếng Việt có dấu đầy đủ, hỗ trợ hai chế độ điều khiển: bấm theo tọa độ (mặc định) hoặc gửi phím tắt gốc của app B (như `Ctrl+M` / `Ctrl+L` trên Antigravity, không cần tọa độ hay di chuyển cửa sổ).

## Cơ chế chính
- **Nút mic nổi**: bấm vào ô nhập chữ ở cửa sổ của bạn (Zalo, Telegram, Word...) thì một nút mic tròn nhỏ hiện cạnh con trỏ (hoặc neo góc phải trên ô nhập). Bấm nút: lần 1 bật mic ở ứng dụng AI rồi quay về cửa sổ của bạn; lần 2 dừng mic, lấy chữ và dán về. Chuột phải vào nút mic để dừng, hủy trạng thái ghi âm, ẩn nút hoặc mở Cài đặt.
- **Phím tắt bật/tắt ghi âm** (mặc định F8): đổi hoặc tắt hẳn trong **Cài đặt > Phím tắt & Chung**.
- **Bảo toàn clipboard & tránh xung đột `Ctrl+C` kép**: ưu tiên đọc chữ trực tiếp qua UI Automation (UIA) trước, dự phòng bằng `Ctrl+Insert`, sau khi dán xong tự khôi phục lại clipboard gốc của bạn.
- **Profile đa màn hình / đa máy**: tự động lưu riêng tọa độ vị trí cửa sổ và 3 nút theo từng cấu hình màn hình (`%COMPUTERNAME%` + độ phân giải + DPI). Chuyển giữa máy công ty và máy nhà không làm mất tọa độ đã cài.
- **Ghim cửa sổ B mục tiêu**: chọn đúng cửa sổ AI khi mở nhiều cửa sổ cùng lúc (menu khay > **Chọn cửa sổ ... mục tiêu**).

## Tạm dừng và tiếp tục
Bấm trái **một lần** vào biểu tượng VoiceToApp ở khay hệ thống (cạnh đồng hồ) để **tạm dừng**: biểu tượng chuyển **màu đỏ**, nút mic nổi ẩn đi, phím tắt được nhả về cho ứng dụng đang dùng. Bấm trái lần nữa để **tiếp tục** (biểu tượng xanh). Bấm đúp nhanh chỉ tính một lần.

Nếu lỡ thao tác tay làm lệch trạng thái ghi âm trên ứng dụng AI, bấm chuột phải vào biểu tượng khay và chọn **Đặt lại trạng thái (hủy ghi âm)**.

## Cài đặt (làm một lần cho mỗi bộ màn hình)
1. Cài [AutoHotkey v2](https://www.autohotkey.com/).
2. Chạy `run_voicetoapp.bat` (hoặc launcher tương ứng, hay đổi ứng dụng B trong menu khay).
3. Mở ứng dụng AI, đặt cửa sổ ở vị trí và kích thước bạn muốn.
4. Bấm chuột phải biểu tượng script ở khay, chọn **Cài đặt... > Vị trí nút**: cài nút Mic, ô nhập và nút Dừng (nếu có).

Tọa độ lưu ở `%LOCALAPPDATA%\VoiceToApp\<App>.ini`, cài đặt chung lưu ở `Settings.ini`. Chỉ chạy một tiến trình mỗi lúc.

## Các file
```text
├── VoiceToApp_Rev6.2.ahk   # Script thống nhất cho Agy, Claude, Gemini, GPT
├── template/               # Mẫu chung và generate.py (sinh script + kiểm tra trùng tên)
├── CLAUDE.md               # Quy tắc dự án
├── BAN-GIAO.md             # Trạng thái và việc đang chờ
├── LICHSU-REV.md           # Lịch sử các Rev
├── LICENSE                 # MIT License
└── README.md
```

## Giấy phép
MIT License, xem tệp [LICENSE](LICENSE).

---

## English

**VoiceToApp** is an AutoHotkey v2 script for Windows. You dictate in an AI app (**Agy / Antigravity**, **Claude**, **Gemini** or **ChatGPT**); the script captures the edited text, pastes it into your working window (Zalo, Telegram, Messenger, Word...), and restores your original clipboard.

Starting with **Rev6.0+**, all four targets are unified into a single script (`VoiceToApp_Rev6.2.ahk`). You can launch a specific target via `run_voicetoapp*.bat` or switch the active AI app on the fly from the system tray menu.

### Highlights
- **Coordinate or Shortcut control mode:** choose per AI app between coordinate clicking (works everywhere) and native app shortcuts (e.g. `Ctrl+M` / `Ctrl+L` on Antigravity — no calibration and no window moving required).
- **Floating mic button:** click any text field to show a DPI-aware floating mic button near your cursor (or anchored to the input box's top-right corner). Click once to start recording and return focus; click again to stop and paste. Right-click the mic button for quick actions (stop, reset recording state, hide, or Settings).
- **Hotkey toggle** (default `F8`): customize or disable completely in **Settings > Hotkeys & General**.
- **Clipboard preservation & safe text capture:** prioritizes UI Automation (`ValuePattern` / `TextPattern`) with `Ctrl+Insert` fallback to avoid triggering double-`Ctrl+C` popups (such as STranslate), then restores your previous clipboard after pasting.
- **Multi-monitor / multi-PC profiles:** coordinates are saved per display configuration (`%COMPUTERNAME%` + resolution + DPI), with automatic migration from Rev5.x `[B]` layouts.
- **Target window pinning:** pin a specific AI window when multiple instances are open.
- **Tray icon:** left-click to pause/resume (red/blue icon); right-click to switch AI app, select target window, reset stuck recording state, or open Settings.

### Setup (once per display setup)
1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Run `VoiceToApp_Rev6.2.ahk` (or a `run_voicetoapp*.bat` launcher).
3. Open your AI app and position/size its window as desired.
4. Right-click the tray icon -> **Settings > Button positions** to calibrate the Mic button, input box, and Stop button (if separate).

### License
[MIT](LICENSE).
