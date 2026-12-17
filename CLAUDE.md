# Quy tắc dự án VoiceToApp

Đây là nguồn quy tắc chính thức của dự án khi làm việc ở thư mục `01_REPO_GITHUB`.

## Mục đích
Script AutoHotkey v2 cho Windows. Người dùng ở lại phần mềm A (Zalo, Telegram, Messenger, Word...). Script bật mic ở phần mềm B (`Agy`, `Claude`, `Gemini` hoặc `GPT`), chờ B chuyển giọng nói thành văn bản đã sửa câu, dán chữ về A và khôi phục clipboard gốc. Từ Rev6.0, cả bốn ứng dụng B dùng chung một script thống nhất (`VoiceToApp_Rev6.2.ahk`). Hỗ trợ cả chế độ bấm tọa độ và chế độ gửi phím tắt trực tiếp của app B.

## Cấu trúc thư mục
- Cách tổ chức ba tầng của người dùng (giống các dự án khác): `01_REPO_GITHUB` (bản mới nhất, lên GitHub), `02_LOCAL_RUNTIME` (chạy cục bộ, không lên git), `03_ONEDRIVE_BACKUP` (bản cũ). Không đổi cách tổ chức này.
- `01_REPO_GITHUB` (git, kho riêng tư): chỉ giữ **Rev mới nhất** (`VoiceToApp_Rev<số>.ahk`), cùng `CLAUDE.md`, `BAN-GIAO.md`, `LICHSU-REV.md`, `README.md`, `.gitignore` và thư mục `template\`. Không để file thừa khác trong git.
- `02_LOCAL_RUNTIME`: từ Rev5.1 script không dùng thư mục này nữa (ini và log nằm ở `%LOCALAPPDATA%`), nhưng vẫn giữ thư mục theo cách tổ chức ba tầng. Không tự xoá nội dung khi chưa hỏi người dùng.
- `03_ONEDRIVE_BACKUP\revisions`: các Rev cũ (bao gồm Rev5.1 đến Rev5.9). Không đưa lên git.
- Thư mục gốc dự án (ngoài repo, không lên git): bốn launcher `run_voicetoapp*.bat` (truyền tham số `Agy`/`Claude`/`Gemini`/`GPT` vào script thống nhất), `commit_rev.bat` và `commit_rev.ps1`, `commit_message.txt`.
- Toạ độ nút theo profile màn hình và nhật ký của từng ứng dụng B nằm ở `%LOCALAPPDATA%\VoiceToApp\` (file `<App>.ini`, `<App>.log`, `Settings.ini`). Không đưa lên git.

## Quy tắc đánh số Rev
- Hiện tại là **Rev6.2**. Mỗi lần sửa tăng số sau dấu chấm thêm 1: 6.2 rồi **6.3**, 6.4... Số sau dấu chấm là số nguyên, không phải số thập phân, nên sau 6.9 là **6.10**, không phải 7.0.
- Chỉ lên bản lớn tiếp theo (7.0) khi người dùng nói rõ.
- Khi so sánh Rev bằng script, so theo số nguyên (`commit_rev.ps1` đã dùng `[version]`).
- Tên file: `VoiceToApp_Rev<số>.ahk`. Dòng đầu phần chú thích trong file ghi đúng số Rev.
- Cách làm: chỉ sửa mẫu `template\VoiceToApp_template.ahk`, đổi `REV` trong `template\generate.py`, rồi chạy `python template\generate.py` để sinh script mới và kiểm tra trùng tên. Không sửa tay trực tiếp file sinh ra.

## Quy trình khi có Rev mới
1. Đầu phiên: `git pull --rebase origin master`, rồi đọc `BAN-GIAO.md` và `LICHSU-REV.md`.
2. Copy Rev cũ sang `03_ONEDRIVE_BACKUP\revisions`.
3. Đối chiếu đủ file ở bản sao lưu, rồi mới xoá Rev cũ khỏi `01_REPO_GITHUB`.
4. Thêm Rev mới vào `01_REPO_GITHUB`. Cập nhật `LICHSU-REV.md` và `BAN-GIAO.md`.
5. Commit và push theo kiểu fast-forward. Không dùng `force push`. Lịch sử git vẫn giữ mọi Rev cũ.
6. Rev nào chưa chạy thử trên máy thật thì ghi rõ phạm vi đã kiểm tra trong `BAN-GIAO.md`.

## Quyết định kỹ thuật đã chốt (đừng đổi nếu chưa hỏi)
- Chỉ dùng toạ độ tương đối trong cửa sổ B. Không nhận diện hình ảnh vì quá chậm.
- Đặt con trỏ bằng `SetCursorPos` (toạ độ vật lý), hỗ trợ nhiều màn hình khác tỷ lệ phóng to.
- Trước khi bấm, kiểm tra cửa sổ dưới con trỏ thuộc B (hoặc popup của B). Trước khi gửi phím xóa/copy, kiểm tra đúng `HWND` cửa sổ B đang active (chống transient `NULL` của Windows). Không bao giờ gửi `Ctrl+A`, `Ctrl+C` vào cửa sổ khác.
- Lưu vị trí, kích thước và trạng thái phóng to của cửa sổ B theo từng profile cấu hình màn hình (`B_<COMPUTERNAME>_<màn hình>`). Tự động chuyển dữ liệu `[B]` cũ nếu còn nằm trên màn hình. `WinMove` tối đa 3 lần khi chuyển màn hình khác DPI.
- Đọc chữ từ B ưu tiên qua UI Automation (`ValuePattern` / `TextPattern`) để không chạm clipboard và không kích hoạt các phần mềm bắt `Ctrl+C` kép (như `STranslate`); dự phòng bằng `Ctrl+A` rồi `Ctrl+Insert` (chỉ dùng `Ctrl+C` giãn cách > 560 ms nếu ứng dụng bỏ qua `Ctrl+Insert`). Xoá ô nhập của B bằng `Ctrl+A` rồi `BackSpace`. Bảo toàn clipboard gốc bằng `ClipboardAll()`.
- AutoHotkey v2 không cho tên biến trùng tên hàm (không phân biệt hoa thường, kể cả hàm dựng sẵn). `template\generate.py` tự kiểm tra trùng tên trước khi ghi file. Không bỏ bước này.
- Nút mic nổi (`WS_EX_NOACTIVATE`): tự co giãn theo DPI màn hình chứa con trỏ, có tùy chọn neo góc phải ô nhập và menu chuột phải. Không bao giờ hỏi UI Automation về cửa sổ của chính script (`IsOwnWindow`).
- Tạm dừng/tiếp tục bằng bấm trái biểu tượng khay: dùng `paused`, `OnMessage(0x404, TrayNotify)` (kiểm tra `hwnd = A_ScriptHwnd`), `ApplyPausedState`, `SetTrayState`. Không dùng `Suspend` hoặc `ClickCount`.

## Cách làm việc với người dùng
- Trả lời bằng tiếng Việt, ngắn, rõ, ít bảng. Người dùng nghe bằng đọc văn bản thành tiếng.
- Mỗi lần giao bản mới: nêu Rev, thay đổi chính, và việc người dùng cần thử.
- Chỉ code dự án này đưa lên GitHub, kho riêng tư.

## Thực tế trong thư mục dự án
- Kho git nằm ở `01_REPO_GITHUB`, nhánh `master`, remote `origin`.
- Không để file shortcut `.lnk` trong repo (đã thêm `*.lnk` vào `.gitignore`).
- Trong `03_ONEDRIVE_BACKUP\revisions`, hai file `VoiceToApp (claude)_v5.ahk` và `(agy)_v5.ahk` có nội dung giống hệt Rev4.0 (nhận diện hình ảnh), không phải Rev5.

## Commit tự động khi có Rev mới
- Danh tính git chỉ đặt trong repo (không dùng `--global`): tên `datbi201`, email `343996192+datbi201@users.noreply.github.com`.
- Ghi lại `commit_message.txt` ở thư mục gốc dự án cho Rev mới, commit và `git push origin master` (không dùng `--force`).
