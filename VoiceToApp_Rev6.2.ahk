#Requires AutoHotkey v2.0
#SingleInstance Force
; ============================================================
; VoiceToApp (Unified) - Rev6.2
; Ban o cua so A. Bam vao o nhap chu thi hien nut mic nho; bam nut mic (hoac phim tat
; bat/tat ghi am, mac dinh F8) de bat/dung mic cua ung dung B (Agy/Claude/Gemini/GPT),
; chu duoc dan ve A va giu nguyen clipboard goc.
;
; CAI DAT MOT LAN: bam chuot phai bieu tuong script o khay he thong -> "Cai dat..."
; -> the "Vi tri nut" (nut Mic, o nhap chu, nut Dung).
; BAM TRAI MOT LAN vao bieu tuong script o khay he thong: TAM DUNG (bieu tuong DO), bam lan nua: TIEP TUC.
; Toa do + vi tri + kich thuoc cua so duoc luu theo tung profile man hinh vao
;   %LOCALAPPDATA%\VoiceToApp\<App>.ini
; ============================================================
CoordMode "Mouse", "Screen"
CoordMode "ToolTip", "Screen"
SetTitleMatchMode 2
SetWinDelay 0
SetMouseDelay 0
SetKeyDelay 0

; ===== CAU HINH MAC DINH =====
APPS_CFG := Map(
    "Agy", ["ahk_exe Antigravity.exe"],
    "Claude", ["ahk_exe claude.exe"],
    "Gemini", ["ahk_exe Gemini.exe", "Gemini ahk_exe chrome.exe", "Gemini ahk_exe msedge.exe", "Gemini ahk_exe firefox.exe"],
    "GPT", ["ahk_exe ChatGPT.exe", "ChatGPT ahk_exe chrome.exe", "ChatGPT ahk_exe msedge.exe", "ChatGPT ahk_exe firefox.exe"]
)
APP_ORDER := ["Agy", "Claude", "Gemini", "GPT"]
APP_LABELS := Map("Agy", "Agy (Antigravity)", "Claude", "Claude", "Gemini", "Gemini", "GPT", "GPT")

RETURN_TO_A := true            ; true: bat mic xong quay ve A ngay
MAX_SAFE_CHARS := 15000        ; vuot muc nay se hoi xac nhan truoc khi dan (tranh copy nham ca trang)
; Cac muc duoi day la GIA TRI MAC DINH cho lan chay dau. Doi bang cua so "Cai dat".
DEF_APP := "Agy"
DEF_BEEP := false              ; true: phat tieng bip (cao = bat dau ghi, thap = da dan xong)
DEF_KEEP_CLIP := true          ; true: khoi phuc clipboard goc sau khi dan xong
DEF_AUTO_LAYOUT := true        ; true: tu dua cua so ve vi tri/kich thuoc da luu (che do toa do)
HOTKEY_ON := true              ; true: dung phim tat bat/tat ghi am
HOTKEY_TOGGLE := "F8"          ; phim tat bat/tat ghi am
MIC_ICON := true               ; true: bam vao o nhap chu o cua so A thi hien nut mic nho
MIC_SIZE := 30                 ; kich thuoc nut mic (px, o ti le 100%)
MIC_BLINK_MS := 400            ; chu ky nhap nhay cua nut mic khi dang ghi am (ms)
MIC_USE_UIA := true            ; true: dung UI Automation de nhan biet o nhap chu
MIC_ANCHOR_BOX := false        ; true: neo nut mic o goc phai tren o nhap; false: canh con tro chuot
MIC_EXCLUDE := "claude.exe|chatgpt.exe|antigravity.exe|gemini.exe"

FOCUS_DELAY := 80              ; ms cho cua so on dinh truoc khi bam
BACK_DELAY := 150              ; ms sau khi bam mic, truoc khi quay ve A
STOP_WAIT := 250               ; ms sau khi bam dung, truoc khi copy chu
POLL_MS := 120                 ; ms giua cac lan copy kiem tra chu da dich xong
MAX_POLL := 25                 ; so lan kiem tra toi da (~3-4 giay neu B dich cham)
PASTE_WAIT := 180              ; ms cho cua so A doc clipboard sau Ctrl+V truoc khi khoi phuc clipboard goc
; =============================

dataDir := EnvGet("LOCALAPPDATA") "\VoiceToApp"
try DirCreate(dataDir)
settingsIni := dataDir "\Settings.ini"

APP_NAME := DEF_APP
B_CANDIDATES := APPS_CFG[APP_NAME]
ini := dataDir "\" APP_NAME ".ini"
logFile := dataDir "\" APP_NAME ".log"

recording := false
toggling := false
targetA := 0
pinnedHwnd := 0
bProc := ""
uiaObj := 0
micGui := 0
micBtn := 0
micSize := 0
micShown := false
micPhase := false
micColor := ""
micHost := 0
clickX := 0
clickY := 0
clickWin := 0
clickShape := ""
recheck := 0
lastFw := ""
settingsGui := 0
pickGui := 0
cfgBeep := DEF_BEEP
cfgKeepClip := DEF_KEEP_CLIP
cfgAutoLayout := DEF_AUTO_LAYOUT
cfgOn := MIC_ICON
cfgUia := MIC_USE_UIA
cfgAnchorBox := MIC_ANCHOR_BOX
cfgSize := MIC_SIZE
cfgBlink := MIC_BLINK_MS
cfgKeyOn := HOTKEY_ON
cfgKey := HOTKEY_TOGGLE
activeKey := ""
calibName := ""
paused := false
trayBusy := false
lastTrayTick := 0
trayRunName := ""
trayPinName := ""
trayArrName := ""
appSubMenu := 0
iconRun := ""
iconPaused := ""
exclList := []

InitAppFromArgs()
LoadSettings()
ApplyActiveApp(APP_NAME, false)
TrimLogIfNeeded()
SetupTray()
ApplyToggleKey()
if cfgOn
    MicInit()

; --- PHIM TAT & CHUOT ---
~LButton:: OnAnyClick()

ResolveAppName(raw) {
    t := Trim(raw)
    t := RegExReplace(t, "^--?app[=:]?", "")
    for k in APP_ORDER {
        if (StrLower(k) = StrLower(t))
            return k
    }
    return ""
}

InitAppFromArgs() {
    global APP_NAME
    saved := IniRead(settingsIni, "General", "LastApp", DEF_APP)
    resolved := ResolveAppName(saved)
    APP_NAME := (resolved != "") ? resolved : DEF_APP
    if (A_Args.Length >= 1) {
        for idx, arg in A_Args {
            if (StrLower(arg) = "--app" && idx < A_Args.Length) {
                r := ResolveAppName(A_Args[idx + 1])
                if (r != "") {
                    APP_NAME := r
                    break
                }
            }
            r := ResolveAppName(arg)
            if (r != "") {
                APP_NAME := r
                break
            }
        }
    }
}

TrimLogIfNeeded() {
    try {
        if (FileExist(logFile) && FileGetSize(logFile) > 200000)
            FileDelete(logFile)
    }
}

ApplyActiveApp(newApp, persist := true) {
    global APP_NAME, B_CANDIDATES, ini, logFile, pinnedHwnd, bProc
    APP_NAME := newApp
    B_CANDIDATES := APPS_CFG[APP_NAME]
    ini := dataDir "\" APP_NAME ".ini"
    logFile := dataDir "\" APP_NAME ".log"
    pinnedHwnd := 0
    bProc := ""
    TrimLogIfNeeded()
    if persist
        IniWrite(APP_NAME, settingsIni, "General", "LastApp")
}

Tip(text, ms := 2500) {
    ToolTip(text, 20, 20)
    SetTimer(() => ToolTip(), -ms)
}

PlayBeep(freq, dur := 70) {
    if cfgBeep {
        try SoundBeep(freq, dur)
    }
}

WriteLog(msg) {
    try FileAppend(FormatTime(, "HH:mm:ss") "  " msg "`n", logFile, "UTF-8")
}

; Dat con tro bang SetCursorPos (toa do vat ly) - chinh xac tren nhieu man hinh co ti le phong to khac nhau
SetPos(x, y) {
    DllCall("SetCursorPos", "int", x, "int", y)
}

; Lay DPI cua man hinh chua diem (x, y)
GetMonitorDpi(x, y) {
    rc := Buffer(16, 0)
    NumPut("int", x, "int", y, "int", x + 1, "int", y + 1, rc, 0)
    hMon := DllCall("User32\MonitorFromRect", "ptr", rc, "uint", 2, "ptr")
    dpiX := 96
    dpiY := 96
    try {
        hr := DllCall("Shcore\GetDpiForMonitor", "ptr", hMon, "int", 0, "uint*", &dpiX, "uint*", &dpiY, "int")
        if (hr != 0 || dpiX <= 0)
            dpiX := A_ScreenDPI
    } catch {
        dpiX := A_ScreenDPI
    }
    return dpiX
}

ShowWinInfo() {
    MouseGetPos(&mx, &my, &h)
    boxInfo := 0
    ok := LooksLikeInput(mx, my, &why, &boxInfo)
    Tip("Tiến trình: " WinGetProcessName(h) " | Tiêu đề: " WinGetTitle(h) " | Ô nhập chữ (cửa sổ đang active): " (ok ? "CÓ" : "không") " [" why "]", 9000)
}

; Tim tat ca cua so B khop danh sach mau
ListBWindows() {
    wins := []
    seen := Map()
    for c in B_CANDIDATES {
        for h in WinGetList(c) {
            if !seen.Has(h) {
                seen[h] := true
                t := ""
                p := ""
                try t := WinGetTitle(h)
                try p := WinGetProcessName(h)
                wins.Push({hwnd: h, title: t, proc: p})
            }
        }
    }
    return wins
}

; Tim cua so B: uu tien cua so da ghim neu van con ton tai
FindB() {
    global pinnedHwnd
    if pinnedHwnd {
        if WinExist("ahk_id " pinnedHwnd)
            return pinnedHwnd
        pinnedHwnd := 0
    }
    for c in B_CANDIDATES {
        h := WinExist(c)
        if h
            return h
    }
    return 0
}

; ---------- PROFILE MAN HINH & LUU / KHOI PHUC VI TRI CUA SO ----------

; Chu ky he thong man hinh hien tai (sap xep theo toa do de on dinh)
DisplaySig() {
    cnt := MonitorGetCount()
    mons := []
    Loop cnt {
        MonitorGet(A_Index, &l, &t, &r, &b)
        w := r - l
        h := b - t
        dpi := GetMonitorDpi((l + r) // 2, (t + b) // 2)
        pct := Round(dpi * 100 / 96)
        mons.Push({l: l, t: t, tag: w "x" h "@" pct})
    }
    ; Sap xep don gian theo (l, t)
    Loop mons.Length {
        i := A_Index
        j := i + 1
        while (j <= mons.Length) {
            if (mons[j].l < mons[i].l || (mons[j].l = mons[i].l && mons[j].t < mons[i].t)) {
                tmp := mons[i]
                mons[i] := mons[j]
                mons[j] := tmp
            }
            j += 1
        }
    }
    sig := ""
    for m in mons
        sig .= (sig = "" ? "" : "+") m.tag
    return A_ComputerName "_" sig
}

DisplayFriendlyName() {
    cnt := MonitorGetCount()
    parts := []
    Loop cnt {
        MonitorGet(A_Index, &l, &t, &r, &b)
        dpi := GetMonitorDpi((l + r) // 2, (t + b) // 2)
        parts.Push((r - l) "x" (b - t) "@" Round(dpi * 100 / 96) "%")
    }
    s := ""
    for p in parts
        s .= (s = "" ? "" : " + ") p
    return cnt " màn (" s ")"
}

LayoutSection() {
    return "B_" DisplaySig()
}

; Tu dong chuyen du lieu [B] cu (Rev5.x) sang profile man hinh hien tai neu toa do con nam trong man hinh
EnsureProfileMigrated() {
    sec := LayoutSection()
    if (IniRead(ini, sec, "WinW", "") != "")
        return sec
    oldW := IniRead(ini, "B", "WinW", "")
    oldH := IniRead(ini, "B", "WinH", "")
    if (oldW = "" || oldH = "")
        return sec
    oldX := IniRead(ini, "B", "WinX", "")
    oldY := IniRead(ini, "B", "WinY", "")
    if (oldX != "" && oldY != "") {
        if !OnScreen(Integer(oldX), Integer(oldY), Integer(oldW), Integer(oldH))
            return sec
    }
    for k in ["WinX", "WinY", "WinW", "WinH", "WinState", "MicX", "MicY", "InputX", "InputY", "StopX", "StopY"] {
        v := IniRead(ini, "B", k, "")
        if (v != "")
            IniWrite(v, ini, sec, k)
    }
    WriteLog("Chuyen toa do [B] cu sang profile " sec)
    return sec
}

ReadBIni(key, defaultVal := "") {
    sec := EnsureProfileMigrated()
    return IniRead(ini, sec, key, defaultVal)
}

WriteBIni(key, val) {
    sec := LayoutSection()
    IniWrite(val, ini, sec, key)
}

DeleteBIni(key) {
    sec := LayoutSection()
    try IniDelete(ini, sec, key)
}

Calib(name) {
    global pinnedHwnd
    bHwnd := FindB()
    if !bHwnd {
        Tip("Không tìm thấy cửa sổ " APP_NAME ". Hãy mở trước.", 4000)
        WriteLog("Calib " name " that bai: khong tim thay cua so " APP_NAME)
        return
    }
    MouseGetPos(&mx, &my, &hover)
    rootOwner := 0
    try rootOwner := DllCall("GetAncestor", "ptr", hover, "uint", 3, "ptr")
    if (hover != bHwnd && rootOwner != bHwnd) {
        pn := ""
        try pn := WinGetProcessName(hover)
        Tip("Con trỏ đang ở cửa sổ '" pn "', không phải cửa sổ " APP_NAME " mục tiêu. Chưa lưu.", 4000)
        WriteLog("Calib " name " bo qua: chuot o cua so khac (" pn ")")
        return
    }
    pinnedHwnd := bHwnd
    WinGetPos(&wx, &wy, &ww, &wh, bHwnd)
    st := WinGetMinMax(bHwnd)
    if (st = -1)
        st := 0

    sec := EnsureProfileMigrated()
    note := ""
    oldW := IniRead(ini, sec, "WinW", "")
    oldH := IniRead(ini, sec, "WinH", "")
    oldS := IniRead(ini, sec, "WinState", "")
    if (oldW != "" && oldH != "") {
        changed := (Abs(ww - Integer(oldW)) > 2 || Abs(wh - Integer(oldH)) > 2)
        if (oldS != "" && st != Integer(oldS))
            changed := true
        if changed {
            for k in ["Mic", "Input", "Stop"]
                for ax in ["X", "Y"]
                    try IniDelete(ini, sec, k ax)
            note := " | Kích thước cửa sổ đã đổi: các nút cũ của profile này bị xóa, hãy cài lại đủ 3 vị trí."
        }
    }

    WriteBIni(name "X", mx - wx)
    WriteBIni(name "Y", my - wy)
    WriteBIni("WinX", wx)
    WriteBIni("WinY", wy)
    WriteBIni("WinW", ww)
    WriteBIni("WinH", wh)
    WriteBIni("WinState", st)
    PlayBeep(1000, 60)
    Tip("Đã lưu " name ": " (mx - wx) "," (my - wy) " | cửa sổ " ww "x" wh " tại " wx "," wy note, 4500)
    WriteLog("Calib " name " [" sec "] | chuot " mx "," my " | cua so " wx "," wy " " ww "x" wh " state=" st)
}

RectMatch(hwnd, sx, sy, sw, sh, checkPos := true) {
    WinGetPos(&x, &y, &w, &h, hwnd)
    if (Abs(w - sw) > 3 || Abs(h - sh) > 3)
        return false
    if (checkPos && (Abs(x - sx) > 2 || Abs(y - sy) > 2))
        return false
    return true
}

; Tam cua so co nam trong mot man hinh dang noi khong
OnScreen(x, y, w, h) {
    cx := x + w // 2
    cy := y + h // 2
    Loop MonitorGetCount() {
        MonitorGet(A_Index, &l, &t, &r, &b)
        if (cx >= l && cx < r && cy >= t && cy < b)
            return true
    }
    return false
}

; Dua cua so B ve dung vi tri/kich thuoc luc cai dat. Tra ve true neu san sang de bam.
EnsureLayout(hwnd) {
    sw := ReadBIni("WinW", "")
    sh := ReadBIni("WinH", "")
    if (sw = "" || sh = "")
        return true
    sw := Integer(sw)
    sh := Integer(sh)
    sx := ReadBIni("WinX", "")
    sy := ReadBIni("WinY", "")
    if (sx = "" || sy = "") {
        if RectMatch(hwnd, 0, 0, sw, sh, false)
            return true
        Tip("Kích thước cửa sổ " APP_NAME " đã đổi. Hãy cài lại (Cài đặt > Vị trí nút).", 5000)
        WriteLog("Layout cu: kich thuoc khong khop " sw "x" sh)
        return false
    }
    sx := Integer(sx)
    sy := Integer(sy)
    wantMax := (Integer(ReadBIni("WinState", "0")) = 1)

    mm := WinGetMinMax(hwnd)
    if (mm = (wantMax ? 1 : 0) && RectMatch(hwnd, sx, sy, sw, sh))
        return true

    if !cfgAutoLayout {
        if RectMatch(hwnd, sx, sy, sw, sh, false)
            return true
        Tip("Kích thước cửa sổ " APP_NAME " đã đổi. Hãy cài lại (Cài đặt > Vị trí nút).", 5000)
        WriteLog("Tu dong xep cua so tat va kich thuoc khong khop " sw "x" sh)
        return false
    }

    if !OnScreen(sx, sy, sw, sh) {
        Tip("Vị trí đã lưu của " APP_NAME " nằm ngoài màn hình. Hãy cài lại (Cài đặt > Vị trí nút).", 6000)
        WriteLog("Layout ngoai man hinh: " sx "," sy " " sw "x" sh)
        return false
    }

    WriteLog("Dua cua so ve " sx "," sy " " sw "x" sh " (max=" wantMax ")")
    Loop 2 {
        if (WinGetMinMax(hwnd) = 0)
            break
        WinRestore(hwnd)
        Sleep 60
    }
    WinMove(sx, sy, sw, sh, hwnd)
    Sleep 100
    WinMove(sx, sy, sw, sh, hwnd)        ; lan 2: on dinh khi chuyen giua cac man hinh khac DPI
    if wantMax {
        WinMaximize(hwnd)
        Sleep 150
    } else {
        Sleep 60
        if !RectMatch(hwnd, sx, sy, sw, sh, false) {
            Sleep 80
            WinMove(sx, sy, sw, sh, hwnd) ; lan 3: du phong cho Electron/Chrome doi DPI cham
            Sleep 60
        }
    }
    if RectMatch(hwnd, sx, sy, sw, sh, false)
        return true
    WinGetPos(, , &w, &h, hwnd)
    Tip("Không đưa được " APP_NAME " về đúng kích thước (" w "x" h " thay vì " sw "x" sh "). Hãy cài lại (Cài đặt > Vị trí nút).", 6000)
    WriteLog("Khong khop sau WinMove: " w "x" h " thay vi " sw "x" sh)
    return false
}

ArrangeNow() {
    global bProc
    bHwnd := FindB()
    if !bHwnd {
        Tip("Không tìm thấy cửa sổ " APP_NAME ". Hãy mở trước.", 4000)
        return
    }
    bProc := WinGetProcessName(bHwnd)
    if EnsureLayout(bHwnd)
        Tip("Cửa sổ " APP_NAME " đã ở đúng vị trí đã cài đặt.")
}

; ---------- CHUYEN CUA SO VA BAM ----------

ActivateWin(hwnd) {
    if WinActive(hwnd)
        return true
    Loop 4 {
        if (WinGetMinMax(hwnd) = -1)
            WinRestore(hwnd)
        if (A_Index = 2) {
            WinSetAlwaysOnTop(1, hwnd)
            WinSetAlwaysOnTop(0, hwnd)
        }
        if (A_Index >= 3)
            Send "{Alt down}{Alt up}"
        WinActivate(hwnd)
        if WinWaitActive(hwnd, , 0.6)
            return true
    }
    return false
}

BIsActive(bHwnd := 0) {
    if bHwnd {
        Loop 4 {
            act := WinExist("A")
            if (act = bHwnd)
                return true
            if (act != 0)
                return false
            Sleep 30
        }
        return false
    }
    try return WinGetProcessName("A") = bProc
    return false
}

; Chi bam khi duoi con tro dung la cua so B (hoac popup cua B)
ClickAt(x, y, bHwnd) {
    SetPos(x, y)
    Sleep 40
    MouseGetPos(, , &under)
    rootOwner := 0
    try rootOwner := DllCall("GetAncestor", "ptr", under, "uint", 3, "ptr")
    if (under != bHwnd && rootOwner != bHwnd) {
        pn := ""
        try pn := WinGetProcessName(under)
        if (pn != bProc) {
            WriteLog("ClickAt " x "," y " BI CHE boi: " pn " (can: " bProc ")")
            return false
        }
    }
    Click()
    return true
}

ClickBtn(hwnd, name) {
    x := ReadBIni(name "X", "")
    y := ReadBIni(name "Y", "")
    if (x = "" || y = "") {
        Tip("Chưa cài đặt vị trí " name " cho profile màn hình này. Mở Cài đặt > Vị trí nút.", 5000)
        WriteLog("Thieu toa do nut " name " trong profile " LayoutSection())
        return false
    }
    WinGetPos(&wx, &wy, , , hwnd)
    return ClickAt(wx + Integer(x), wy + Integer(y), hwnd)
}

BackToA() {
    if targetA
        ActivateWin(targetA)
}

; ---------- NUT MIC NOI TREN O NHAP CHU ----------

MicInit(targetDpi := 0) {
    global micGui, micBtn, micSize
    dpi := (targetDpi > 0) ? targetDpi : A_ScreenDPI
    micSize := Max(16, Round(cfgSize * dpi / 96))
    micGui := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08000000")
    micGui.MarginX := 0
    micGui.MarginY := 0
    micGui.BackColor := "2B6CB0"
    micGui.SetFont("s" Max(8, Round(cfgSize * 0.45 * dpi / A_ScreenDPI)) " cFFFFFF", "Segoe MDL2 Assets")
    micBtn := micGui.Add("Text", "x0 y0 w" micSize " h" micSize " Center 0x200 0x100 BackgroundTrans", Chr(0xE720))
    micBtn.OnEvent("Click", MicClicked)
    micBtn.OnEvent("ContextMenu", MicContextMenu)
    micGui.Show("Hide w" micSize " h" micSize)
    rgn := DllCall("CreateEllipticRgn", "int", 0, "int", 0, "int", micSize + 1, "int", micSize + 1, "ptr")
    DllCall("SetWindowRgn", "ptr", micGui.Hwnd, "ptr", rgn, "int", 1)
    SetTimer(MicTick, cfgBlink)
}

MicDestroy() {
    global micGui, micBtn, micShown, micColor, micSize
    SetTimer(MicTick, 0)
    if micGui {
        micGui.Destroy()
        micGui := 0
        micBtn := 0
    }
    micShown := false
    micColor := ""
    micSize := 0
}

MicClicked(*) {
    WriteLog("Bam nut mic noi")
    ToggleVoice()
}

MicContextMenu(*) {
    ctxMenu := Menu()
    if recording {
        ctxMenu.Add("Dừng và dán chữ", (*) => ToggleVoice())
        ctxMenu.Add("Hủy trạng thái ghi âm (không dán)", (*) => ResetRecording())
        ctxMenu.Add()
    }
    ctxMenu.Add("Ẩn nút mic", (*) => MicHide())
    ctxMenu.Add("Cài đặt...", (*) => ShowSettings())
    ctxMenu.Add(paused ? "Tiếp tục VoiceToApp" : "Tạm dừng VoiceToApp", (*) => TrayToggleRun())
    ctxMenu.Show()
}

MicPaint(col) {
    global micColor
    if (col = micColor || !micGui)
        return
    micColor := col
    micGui.BackColor := col
    DllCall("InvalidateRect", "ptr", micGui.Hwnd, "ptr", 0, "int", 1)
    micBtn.Redraw()
}

MicHide() {
    global micShown
    if micShown && micGui {
        micGui.Hide()
        micShown := false
    }
}

; Hien nut mic theo DPI man hinh tai (x, y), kep trong vung lam viec
MicShowAt(x, y, boxInfo := 0) {
    global micShown, micHost
    dpi := GetMonitorDpi(x, y)
    wantSize := Max(16, Round(cfgSize * dpi / 96))
    if (!micGui || Abs(wantSize - micSize) > 1) {
        MicDestroy()
        MicInit(dpi)
    }
    if (cfgAnchorBox && IsObject(boxInfo) && boxInfo.r > boxInfo.l && boxInfo.b > boxInfo.t && (boxInfo.r - boxInfo.l) <= 1800) {
        px := boxInfo.r - micSize - 6
        py := boxInfo.t - micSize - 6
    } else {
        px := x + 16
        py := y - micSize - 16
    }
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        if (x >= l && x < r && y >= t && y < b) {
            if (py < t)
                py := y + 24
            px := Max(l + 4, Min(px, r - micSize - 4))
            py := Max(t + 4, Min(py, b - micSize - 4))
            break
        }
    }
    micHost := WinExist("A")
    MicPaint(recording ? "E53935" : "2B6CB0")
    micGui.Show("NA x" px " y" py)
    micShown := true
}

MicTick() {
    global micPhase
    if !micShown
        return
    if recording {
        micPhase := !micPhase
        MicPaint(micPhase ? "E53935" : "4A1014")
        return
    }
    micPhase := false
    MicPaint("2B6CB0")
    if toggling
        return
    cur := WinExist("A")
    if (cur && cur != micHost && micGui && cur != micGui.Hwnd)
        MicHide()
}

OnAnyClick() {
    global clickX, clickY, clickWin, clickShape, recheck
    if (!cfgOn || !micGui || paused || recording || toggling)
        return
    if (settingsGui || pickGui || calibName != "")
        return
    clickShape := A_Cursor
    MouseGetPos(&clickX, &clickY, &clickWin)
    if IsOwnWindow(clickWin)
        return
    recheck := 1
    SetTimer(CheckClickedInput, -140)
}

CheckClickedInput() {
    global recheck
    if (paused || recording || toggling || !micGui)
        return
    if (settingsGui || pickGui || calibName != "")
        return
    boxInfo := 0
    ok := LooksLikeInput(clickX, clickY, &why, &boxInfo)
    if (!ok && recheck > 0 && InStr(lastFw, "Chrome")) {
        recheck := 0
        WriteLog("Bam chuot " clickX "," clickY " -> chua thay o nhap, hoi lai [" why "]")
        SetTimer(CheckClickedInput, -350)
        return
    }
    WriteLog("Bam chuot " clickX "," clickY " -> " (ok ? "O NHAP" : "khong phai o nhap") " [" why "]")
    if ok
        MicShowAt(clickX, clickY, boxInfo)
    else
        MicHide()
}

IsOwnWindow(hwnd) {
    if !hwnd
        return false
    try {
        return (WinGetPID(hwnd) = ProcessExist())
    }
    return false
}

; Nhan biet focus hien tai co phai o nhap chu khong.
LooksLikeInput(x, y, &why, &boxInfo) {
    global lastFw
    why := ""
    lastFw := ""
    boxInfo := 0
    hwndA := WinExist("A")
    if !hwndA {
        why := "khong co cua so active"
        return false
    }
    if IsOwnWindow(hwndA) {
        why := "cua so cua chinh VoiceToApp"
        return false
    }
    pn := ""
    try pn := WinGetProcessName(hwndA)
    if IsExcludedApp(pn) {
        why := pn " | ung dung nam trong danh sach loai tru"
        return false
    }
    ; So sanh dung HWND cua so B (tranh chan nham cac cua so Chrome/Edge khac cung tien trinh)
    bw := FindB()
    if (bw && hwndA = bw) {
        why := "dang o cua so " APP_NAME
        return false
    }
    shape := A_Cursor
    caret := HasCaret(hwndA)
    info := cfgUia ? UiaProbe() : 0
    why := pn " | caret=" caret " con tro=" shape
    if info {
        lastFw := info.fw
        boxInfo := info
        why .= " | uia=" info.ctype " aria=" (info.aria != "" ? info.aria : "-") " value=" (info.hasVal ? 1 : 0)
        why .= " ghi_duoc=" ((info.hasVal && !info.ro) ? 1 : 0) " text=" (info.tp ? 1 : 0) " textRo=" (info.textRo = "" ? "-" : info.textRo) " focus=" (info.kf ? 1 : 0)
        why .= " fw=" (info.fw != "" ? info.fw : "-")
        if info.pwd {
            why .= " | o mat khau"
            return false
        }
        if ClassifyInput(info, shape, clickShape) {
            if (info.ctype = 50004 && info.r > info.l
                && (x < info.l - 24 || x > info.r + 24 || y < info.t - 24 || y > info.b + 24)) {
                why .= " | bam ngoai o nhap (" info.l "," info.t "," info.r "," info.b ")"
                return false
            }
            return true
        }
    } else if cfgUia {
        why .= " | uia=khong doc duoc"
    }
    if (caret && shape = "IBeam")
        return true
    return false
}

ClassifyInput(info, shape := "", preShape := "") {
    if (!info.en || !info.kf)
        return false
    role := StrLower(info.aria)
    ro := (info.hasVal && info.ro)
    if (role = "textbox" || role = "searchbox")
        return !ro
    if (info.ctype = 50004 || info.ctype = 50003)          ; Edit, ComboBox
        return !ro
    if (info.ctype = 50030)                                ; Document
        return (info.hasVal && !info.ro)
    if (info.ctype = 50026 || info.ctype = 50025 || info.ctype = 50033) { ; Group, Custom, Pane (Zalo / Electron)
        if (info.hasVal && !info.ro)
            return true
        if (info.tp && !ro) {
            if (info.textRo = 0)
                return true
            if (info.textRo = "" && (shape = "IBeam" || preShape = "IBeam"))
                return true
        }
        return false
    }
    return false
}

HasCaret(hwnd) {
    tid := DllCall("GetWindowThreadProcessId", "ptr", hwnd, "ptr", 0, "uint")
    gti := Buffer(8 + 6 * A_PtrSize + 16, 0)
    NumPut("uint", gti.Size, gti, 0)
    if !DllCall("GetGUIThreadInfo", "uint", tid, "ptr", gti)
        return false
    return NumGet(gti, 8 + 5 * A_PtrSize, "ptr") != 0
}

UiaProp(el, propId) {
    v := Buffer(24, 0)
    ComCall(10, el, "int", propId, "ptr", v)
    vt := NumGet(v, 0, "ushort")
    r := ""
    if (vt = 8) {
        p := NumGet(v, 8, "ptr")
        if p
            r := StrGet(p, "UTF-16")
    } else if (vt = 11) {
        r := (NumGet(v, 8, "short") != 0) ? 1 : 0
    } else if (vt = 3 || vt = 2) {
        r := NumGet(v, 8, "int")
    }
    DllCall("oleaut32\VariantClear", "ptr", v)
    return r
}

; Kiem tra TextRange co thuoc tinh IsReadOnly (40015). Tra ve 1 (read-only), 0 (ghi duoc), "" (khong ho tro).
UiaTextIsReadOnly(el) {
    pat := 0
    rng := 0
    try {
        ComCall(16, el, "int", 10014, "ptr*", &pat)
        if !pat
            return ""
        ComCall(7, pat, "ptr*", &rng)
        if !rng {
            ObjRelease(pat)
            return ""
        }
        v := Buffer(24, 0)
        ComCall(9, rng, "int", 40015, "ptr", v)
        vt := NumGet(v, 0, "ushort")
        res := ""
        if (vt = 11)
            res := (NumGet(v, 8, "short") != 0) ? 1 : 0
        DllCall("oleaut32\VariantClear", "ptr", v)
        ObjRelease(rng)
        ObjRelease(pat)
        return res
    } catch {
        if rng
            ObjRelease(rng)
        if pat
            ObjRelease(pat)
        return ""
    }
}

; Chi so ham (vtable): IUIAutomation 8 = GetFocusedElement;
; IUIAutomationElement 10 = GetCurrentPropertyValue, 43 = BoundingRectangle
UiaProbe() {
    global uiaObj
    el := 0
    try {
        if !IsObject(uiaObj)
            uiaObj := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
        ComCall(8, uiaObj, "ptr*", &el)
        if !el
            return 0
        rc := Buffer(16, 0)
        ComCall(43, el, "ptr", rc)
        ct := UiaProp(el, 30003)
        ct := (ct = "") ? 0 : ct
        tp := (UiaProp(el, 30040) = 1)
        textRo := tp ? UiaTextIsReadOnly(el) : ""
        info := {ctype: ct, kf: (UiaProp(el, 30009) = 1), en: (UiaProp(el, 30010) = 1), pwd: (UiaProp(el, 30019) = 1), fw: UiaProp(el, 30024), tp: tp, textRo: textRo, hasVal: (UiaProp(el, 30043) = 1), ro: (UiaProp(el, 30046) = 1), aria: UiaProp(el, 30101), l: NumGet(rc, 0, "int"), t: NumGet(rc, 4, "int"), r: NumGet(rc, 8, "int"), b: NumGet(rc, 12, "int")}
        ObjRelease(el)
        return info
    } catch {
        if el
            ObjRelease(el)
        uiaObj := 0
        return 0
    }
}

; Doc gia tri chuoi cua phan tu UIA qua ValuePattern (10002) hoac TextPattern (10014)
; IUIAutomationElement 16 = GetCurrentPattern
; ValuePattern 4 = get_CurrentValue
; TextPattern 7 = get_DocumentRange; TextRange 12 = GetText
UiaReadFocusedText() {
    global uiaObj
    el := 0
    pat := 0
    rng := 0
    try {
        if !IsObject(uiaObj)
            uiaObj := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
        ComCall(8, uiaObj, "ptr*", &el)
        if !el
            return ""
        ro := (UiaProp(el, 30046) = 1)
        hasVal := (UiaProp(el, 30043) = 1)
        hasTxt := (UiaProp(el, 30040) = 1)
        ct := UiaProp(el, 30003)
        role := StrLower(UiaProp(el, 30101))
        isEditable := (ct = 50004 || ct = 50003 || role = "textbox" || role = "searchbox" || ((ct = 50026 || ct = 50025 || ct = 50033 || ct = 50030) && hasVal && !ro) || ((ct = 50026 || ct = 50025 || ct = 50033) && hasTxt && !ro && UiaTextIsReadOnly(el) != 1))
        if (!isEditable || (hasVal && ro)) {
            ObjRelease(el)
            return ""
        }
        res := ""
        if hasVal {
            try {
                ComCall(16, el, "int", 10002, "ptr*", &pat)
                if pat {
                    bstr := 0
                    ComCall(4, pat, "ptr*", &bstr)
                    if bstr {
                        res := StrGet(bstr, "UTF-16")
                        DllCall("oleaut32\SysFreeString", "ptr", bstr)
                    }
                    ObjRelease(pat)
                    pat := 0
                }
            } catch {
                if pat {
                    ObjRelease(pat)
                    pat := 0
                }
            }
        }
        if (res = "" && hasTxt) {
            try {
                ComCall(16, el, "int", 10014, "ptr*", &pat)
                if pat {
                    ComCall(7, pat, "ptr*", &rng)
                    if rng {
                        bstr := 0
                        ComCall(12, rng, "int", -1, "ptr*", &bstr)
                        if bstr {
                            res := StrGet(bstr, "UTF-16")
                            DllCall("oleaut32\SysFreeString", "ptr", bstr)
                        }
                        ObjRelease(rng)
                        rng := 0
                    }
                    ObjRelease(pat)
                    pat := 0
                }
            } catch {
                if rng {
                    ObjRelease(rng)
                    rng := 0
                }
                if pat {
                    ObjRelease(pat)
                    pat := 0
                }
            }
        }
        ObjRelease(el)
        return RTrim(res, "`r`n")
    } catch {
        if rng
            ObjRelease(rng)
        if pat
            ObjRelease(pat)
        if el
            ObjRelease(el)
        return ""
    }
}

; ---------- PHIM TAT BAT/TAT GHI AM ----------

KeyToggle(*) {
    ToggleVoice()
}

ApplyToggleKey() {
    global activeKey
    if (activeKey != "") {
        try Hotkey(activeKey, "Off")
        activeKey := ""
    }
    if (cfgKeyOn && cfgKey != "" && !paused) {
        try {
            Hotkey(cfgKey, KeyToggle, "On")
            activeKey := cfgKey
        } catch as e {
            Tip("Không đặt được phím tắt '" cfgKey "': " e.Message, 6000)
            WriteLog("Loi dat phim tat " cfgKey ": " e.Message)
        }
    }
}

; ---------- CHE DO DIEU KHIEN (TOA DO / PHIM TAT) ----------

DefaultAppMicKey() {
    return (APP_NAME = "Agy") ? "^m" : ""
}

DefaultAppInputKey() {
    return (APP_NAME = "Agy") ? "^l" : ""
}

ReadAppControlMode() {
    m := StrLower(Trim(IniRead(ini, "Mode", "ControlMode", "coord")))
    return (m = "hotkey") ? "hotkey" : "coord"
}

ReadAppMicKey() {
    return Trim(IniRead(ini, "Mode", "AppMicKey", DefaultAppMicKey()))
}

ReadAppInputKey() {
    return Trim(IniRead(ini, "Mode", "AppInputKey", DefaultAppInputKey()))
}

WriteAppMode(ctrlMode, micKey, inputKey) {
    IniWrite((ctrlMode = "hotkey") ? "hotkey" : "coord", ini, "Mode", "ControlMode")
    IniWrite(Trim(micKey), ini, "Mode", "AppMicKey")
    IniWrite(Trim(inputKey), ini, "Mode", "AppInputKey")
}

HotkeyToSend(hk) {
    hk := Trim(hk)
    if (hk = "")
        return ""
    mods := ""
    rest := hk
    while (StrLen(rest) > 1 && InStr("^+!#", SubStr(rest, 1, 1))) {
        mods .= SubStr(rest, 1, 1)
        rest := SubStr(rest, 2)
    }
    if (StrLen(rest) > 1 && SubStr(rest, 1, 1) != "{")
        rest := "{" rest "}"
    return mods rest
}

SendAppKey(hk) {
    seq := HotkeyToSend(hk)
    if (seq = "")
        return false
    needReenable := (activeKey != "" && StrLower(hk) = StrLower(activeKey))
    if needReenable {
        try Hotkey(activeKey, "Off")
    }
    Send seq
    if needReenable {
        try Hotkey(activeKey, KeyToggle, "On")
    }
    return true
}

EnsureBInputFocused(bHwnd, appInputKey) {
    if cfgUia {
        probe := UiaProbe()
        if (probe && ClassifyInput(probe))
            return true
    }
    if (appInputKey != "") {
        SendAppKey(appInputKey)
        Sleep 80
        return true
    }
    if (ReadBIni("InputX", "") != "")
        return ClickBtn(bHwnd, "Input")
    return true
}

; ---------- CAI VI TRI NUT ----------

CalibLabel(name) {
    if (name = "Mic")
        return "nút MIC (bật ghi âm)"
    if (name = "Input")
        return "Ô NHẬP CHỮ"
    return "nút DỪNG / XÁC NHẬN"
}

CalibStatus(name) {
    x := ReadBIni(name "X", "")
    y := ReadBIni(name "Y", "")
    return (x = "" || y = "") ? "chưa cài" : "đã cài (" x ", " y ")"
}

StartCalib(name) {
    global calibName
    bHwnd := FindB()
    if !bHwnd {
        Tip("Không tìm thấy cửa sổ " APP_NAME ". Hãy mở " APP_NAME " trước rồi cài lại.", 4000)
        ShowSettings(1)
        return
    }
    calibName := name
    ActivateWin(bHwnd)
    Hotkey("Enter", CalibEnter, "On")
    Hotkey("NumpadEnter", CalibEnter, "On")
    Hotkey("Escape", CalibCancel, "On")
    ToolTip("Rê chuột lên " CalibLabel(name) " của " APP_NAME ", rồi bấm Enter.  (Esc để hủy)", 20, 20)
    SetTimer(CalibCancel, -90000)
}

EndCalib() {
    global calibName
    SetTimer(CalibCancel, 0)
    for k in ["Enter", "NumpadEnter", "Escape"] {
        try Hotkey(k, "Off")
    }
    calibName := ""
    ToolTip()
}

CalibEnter(*) {
    name := calibName
    EndCalib()
    if (name != "")
        Calib(name)
    SetTimer(() => ShowSettings(1), -1200)
}

CalibCancel(*) {
    EndCalib()
    Tip("Đã hủy cài đặt vị trí.", 1500)
    ShowSettings(1)
}

WinInfoLater() {
    Tip("Sau 3 giây sẽ đọc cửa sổ dưới con trỏ chuột. Hãy rê chuột lên chỗ cần xem (ô nhập chữ của ứng dụng khác).", 3000)
    SetTimer(ShowWinInfo, -3200)
}

; ---------- CHON / GHIM CUA SO B MUC TIEU ----------

SelectBWindow() {
    global pickGui, pinnedHwnd
    if pickGui {
        pickGui.Show()
        return
    }
    wins := ListBWindows()
    if (wins.Length = 0) {
        Tip("Không có cửa sổ " APP_NAME " nào đang mở.", 3500)
        return
    }
    pg := Gui("+AlwaysOnTop", "Chọn cửa sổ " APP_NAME " mục tiêu")
    pg.SetFont("s10")
    pickGui := pg
    pg.Add("Text", "w480", "Chọn cửa sổ " APP_NAME " mà bạn muốn dùng làm nơi nhận giọng nói (hữu ích khi mở nhiều cửa sổ cùng lúc):")
    lb := pg.Add("ListBox", "w480 r7")
    items := []
    selIdx := 1
    for idx, w in wins {
        mark := (pinnedHwnd = w.hwnd) ? "[Đang ghim] " : ""
        items.Push(mark w.proc " | " w.title "  (#" w.hwnd ")")
        if (pinnedHwnd = w.hwnd)
            selIdx := idx
    }
    lb.Add(items)
    lb.Choose(selIdx)
    bPin := pg.Add("Button", "xm y+12 w150 Default", "Ghim cửa sổ này")
    bUnpin := pg.Add("Button", "x+8 w170", "Bỏ ghim (tự động)")
    bCancel := pg.Add("Button", "x+8 w100", "Đóng")

    ClosePick(*) {
        global pickGui
        pg.Destroy()
        pickGui := 0
    }
    DoPin(*) {
        global pinnedHwnd
        i := lb.Value
        if (i >= 1 && i <= wins.Length) {
            pinnedHwnd := wins[i].hwnd
            WriteLog("Ghim cua so B: #" pinnedHwnd " (" wins[i].title ")")
            ActivateWin(pinnedHwnd)
            Tip("Đã ghim cửa sổ " APP_NAME ": " wins[i].title, 3000)
        }
        ClosePick()
    }
    DoUnpin(*) {
        global pinnedHwnd
        pinnedHwnd := 0
        WriteLog("Bo ghim cua so B")
        Tip("Đã bỏ ghim. Script sẽ tự chọn cửa sổ " APP_NAME " phù hợp.", 2500)
        ClosePick()
    }
    bPin.OnEvent("Click", DoPin)
    bUnpin.OnEvent("Click", DoUnpin)
    bCancel.OnEvent("Click", ClosePick)
    pg.OnEvent("Close", ClosePick)
    pg.OnEvent("Escape", ClosePick)
    pg.Show()
}

; ---------- CAI DAT & MENU KHAY ----------

NormApp(name) {
    n := StrLower(Trim(name))
    if (StrLen(n) >= 4 && SubStr(n, -4) = ".exe")
        n := SubStr(n, 1, StrLen(n) - 4)
    return RegExReplace(n, "[\s_\-.]+")
}

IsExcludedApp(pn) {
    n := NormApp(pn)
    if (n = "")
        return false
    for item in exclList {
        if (NormApp(item) = n)
            return true
    }
    return false
}

LoadSettings() {
    global cfgBeep, cfgKeepClip, cfgAutoLayout, cfgOn, cfgUia, cfgAnchorBox, cfgSize, cfgBlink, exclList, cfgKeyOn, cfgKey
    cfgBeep := IniRead(settingsIni, "General", "Beep", DEF_BEEP ? 1 : 0) = 1
    cfgKeepClip := IniRead(settingsIni, "General", "KeepClipboard", DEF_KEEP_CLIP ? 1 : 0) = 1
    cfgAutoLayout := IniRead(settingsIni, "General", "AutoLayout", DEF_AUTO_LAYOUT ? 1 : 0) = 1
    cfgOn := IniRead(settingsIni, "Mic", "Enabled", MIC_ICON ? 1 : 0) = 1
    cfgUia := IniRead(settingsIni, "Mic", "UseUIA", MIC_USE_UIA ? 1 : 0) = 1
    cfgAnchorBox := IniRead(settingsIni, "Mic", "AnchorBox", MIC_ANCHOR_BOX ? 1 : 0) = 1
    try {
        cfgSize := Max(16, Min(80, Integer(IniRead(settingsIni, "Mic", "Size", MIC_SIZE))))
    } catch {
        cfgSize := MIC_SIZE
    }
    try {
        cfgBlink := Max(150, Min(2000, Integer(IniRead(settingsIni, "Mic", "BlinkMs", MIC_BLINK_MS))))
    } catch {
        cfgBlink := MIC_BLINK_MS
    }
    raw := IniRead(settingsIni, "Mic", "Excluded", MIC_EXCLUDE)
    exclList := []
    for item in StrSplit(raw, "|") {
        item := Trim(item)
        if (item != "")
            exclList.Push(item)
    }
    cfgKeyOn := IniRead(settingsIni, "Keys", "ToggleOn", HOTKEY_ON ? 1 : 0) = 1
    cfgKey := Trim(IniRead(settingsIni, "Keys", "Toggle", HOTKEY_TOGGLE))
}

SaveSettings() {
    IniWrite(APP_NAME, settingsIni, "General", "LastApp")
    IniWrite(cfgBeep ? 1 : 0, settingsIni, "General", "Beep")
    IniWrite(cfgKeepClip ? 1 : 0, settingsIni, "General", "KeepClipboard")
    IniWrite(cfgAutoLayout ? 1 : 0, settingsIni, "General", "AutoLayout")
    IniWrite(cfgOn ? 1 : 0, settingsIni, "Mic", "Enabled")
    IniWrite(cfgUia ? 1 : 0, settingsIni, "Mic", "UseUIA")
    IniWrite(cfgAnchorBox ? 1 : 0, settingsIni, "Mic", "AnchorBox")
    IniWrite(cfgSize, settingsIni, "Mic", "Size")
    IniWrite(cfgBlink, settingsIni, "Mic", "BlinkMs")
    s := ""
    for item in exclList
        s .= (s = "" ? "" : "|") item
    IniWrite(s, settingsIni, "Mic", "Excluded")
    IniWrite(cfgKeyOn ? 1 : 0, settingsIni, "Keys", "ToggleOn")
    IniWrite(cfgKey, settingsIni, "Keys", "Toggle")
}

SwitchApp(newApp) {
    global trayPinName, trayArrName, settingsGui, pickGui
    if (newApp = APP_NAME)
        return
    if toggling {
        Tip("Đang xử lý, thử lại sau ít giây.", 2500)
        return
    }
    if recording {
        ToggleVoice()
        if recording {
            Tip("Chưa dừng được ghi âm hiện tại, chưa đổi ứng dụng B.", 3500)
            return
        }
    }
    if (calibName != "")
        EndCalib()
    if settingsGui {
        settingsGui.Destroy()
        settingsGui := 0
        ApplyToggleKey()
    }
    if pickGui {
        pickGui.Destroy()
        pickGui := 0
    }
    oldApp := APP_NAME
    ApplyActiveApp(newApp, true)
    for k in APP_ORDER {
        lbl := APP_LABELS[k]
        if (k = APP_NAME)
            appSubMenu.Check(lbl)
        else
            appSubMenu.Uncheck(lbl)
    }
    newPin := "Chọn cửa sổ " APP_NAME " mục tiêu..."
    newArr := "Đưa cửa sổ " APP_NAME " về vị trí đã lưu"
    try A_TrayMenu.Rename(trayPinName, newPin)
    trayPinName := newPin
    try A_TrayMenu.Rename(trayArrName, newArr)
    trayArrName := newArr
    SetTrayState()
    WriteLog("Chuyen ung dung B: " oldApp " -> " APP_NAME)
    Tip("Đã chuyển ứng dụng B sang: " APP_NAME, 2500)
}

ResetRecording() {
    global recording
    if !recording {
        Tip("Không ở trạng thái ghi âm.", 2000)
        return
    }
    recording := false
    ToolTip()
    WriteLog("Dat lai trang thai ghi am thu cong (recording := false)")
    Tip("Đã đặt lại trạng thái ghi âm.", 2500)
}

SetupTray() {
    global trayRunName, trayPinName, trayArrName, appSubMenu, iconRun, iconPaused
    for nm in ["&Suspend Hotkeys", "&Pause Script"] {
        try A_TrayMenu.Delete(nm)
    }
    A_TrayMenu.Add()
    trayRunName := "Tạm dừng (bấm trái biểu tượng)"
    A_TrayMenu.Add(trayRunName, (*) => TrayToggleRun())
    A_TrayMenu.Default := trayRunName
    A_TrayMenu.Add("Đặt lại trạng thái (hủy ghi âm)", (*) => ResetRecording())
    A_TrayMenu.Add()

    appSubMenu := Menu()
    for k in APP_ORDER {
        lbl := APP_LABELS[k]
        appSubMenu.Add(lbl, SwitchApp.Bind(k))
        if (k = APP_NAME)
            appSubMenu.Check(lbl)
    }
    A_TrayMenu.Add("Ứng dụng B", appSubMenu)
    trayPinName := "Chọn cửa sổ " APP_NAME " mục tiêu..."
    A_TrayMenu.Add(trayPinName, (*) => SelectBWindow())
    trayArrName := "Đưa cửa sổ " APP_NAME " về vị trí đã lưu"
    A_TrayMenu.Add(trayArrName, (*) => ArrangeNow())
    A_TrayMenu.Add()
    A_TrayMenu.Add("Cài đặt...", (*) => ShowSettings())
    A_TrayMenu.Add("Hiện nút mic nổi", TrayToggleMic)
    A_TrayMenu.Add("Xem thông tin cửa sổ dưới chuột (sau 3 giây)", (*) => WinInfoLater())
    if cfgOn
        A_TrayMenu.Check("Hiện nút mic nổi")

    iconRun := dataDir "\tray_6.2_run.ico"
    iconPaused := dataDir "\tray_6.2_paused.ico"
    try {
        if (!FileExist(iconRun) || FileGetSize(iconRun) = 0)
            BuildTrayIcon(iconRun, 43, 108, 176)
        if (!FileExist(iconPaused) || FileGetSize(iconPaused) = 0)
            BuildTrayIcon(iconPaused, 229, 57, 53)
    } catch as e {
        iconRun := ""
        iconPaused := ""
        WriteLog("Khong ve duoc bieu tuong khay: " e.Message)
    }
    OnMessage(0x404, TrayNotify)
    SetTrayState()
}

TrayNotify(wParam, lParam, msg, hwnd) {
    global lastTrayTick
    if (hwnd != A_ScriptHwnd)
        return
    if (lParam = 0x202) {
        if (A_TickCount - lastTrayTick > 500) {
            lastTrayTick := A_TickCount
            SetTimer(TrayToggleRun, -10)
        }
        return 0
    }
    if (lParam = 0x203)
        return 0
}

TrayToggleRun(*) {
    global paused, trayBusy
    if (trayBusy || toggling) {
        Tip("VoiceToApp đang xử lý, hãy bấm lại sau ít giây.", 2500)
        return
    }
    if (calibName != "") {
        Tip("Hãy bấm Enter hoặc Esc để kết thúc cài vị trí nút trước.", 3000)
        return
    }
    trayBusy := true
    try {
        if !paused {
            if recording {
                ToggleVoice()
                if recording {
                    Tip("Chưa dừng được ghi âm, nên chưa tạm dừng. Thử lại.", 3500)
                    return
                }
            }
            paused := true
        } else {
            paused := false
        }
        ApplyPausedState()
        WriteLog(paused ? "TAM DUNG qua bieu tuong khay" : "TIEP TUC qua bieu tuong khay")
        Tip(paused ? "ĐÃ TẠM DỪNG VoiceToApp (biểu tượng đỏ). Bấm trái biểu tượng khay để tiếp tục."
            : "ĐÃ TIẾP TỤC VoiceToApp.", 3000)
    } finally {
        trayBusy := false
    }
}

ApplyPausedState() {
    ApplyToggleKey()
    ApplyMicSettings()
    SetTrayState()
}

SetTrayState() {
    global trayRunName
    newName := paused ? "Tiếp tục (bấm trái biểu tượng)" : "Tạm dừng (bấm trái biểu tượng)"
    if (newName != trayRunName) {
        try {
            A_TrayMenu.Rename(trayRunName, newName)
            trayRunName := newName
            A_TrayMenu.Default := newName
        }
    }
    A_IconTip := "VoiceToApp Rev6.2 - " APP_NAME (paused ? " - ĐANG TẠM DỪNG (bấm trái để tiếp tục)" : " - đang chạy (bấm trái để tạm dừng)")
    ico := paused ? iconPaused : iconRun
    if (ico != "") {
        try TraySetIcon(ico)
    }
}

BuildTrayIcon(path, cr, cg, cb) {
    sizes := [16, 32, 48]
    imgs := []
    total := 6 + 16 * sizes.Length
    for sz in sizes {
        img := IconImage(sz, cr, cg, cb)
        imgs.Push(img)
        total += img.Size
    }
    buf := Buffer(total, 0)
    NumPut("ushort", 0, "ushort", 1, "ushort", sizes.Length, buf, 0)
    off := 6 + 16 * sizes.Length
    for i, sz in sizes {
        ent := 6 + 16 * (i - 1)
        NumPut("uchar", sz, "uchar", sz, "uchar", 0, "uchar", 0, "ushort", 1, "ushort", 32, "uint", imgs[i].Size, "uint", off, buf, ent)
        DllCall("RtlMoveMemory", "ptr", buf.Ptr + off, "ptr", imgs[i].Ptr, "uptr", imgs[i].Size)
        off += imgs[i].Size
    }
    fh := FileOpen(path, "w")
    fh.RawWrite(buf, buf.Size)
    fh.Close()
}

IconImage(sz, cr, cg, cb) {
    maskRow := ((sz + 31) // 32) * 4
    pixBytes := sz * sz * 4
    img := Buffer(40 + pixBytes + maskRow * sz, 0)
    NumPut("uint", 40, "int", sz, "int", sz * 2, "ushort", 1, "ushort", 32, "uint", 0, "uint", pixBytes + maskRow * sz, img, 0)
    ss := 4
    Loop sz {
        py := A_Index - 1
        row := sz - 1 - py
        Loop sz {
            px := A_Index - 1
            inC := 0
            inG := 0
            Loop ss {
                sy := A_Index - 1
                Loop ss {
                    sx := A_Index - 1
                    u := ((px + (sx + 0.5) / ss) / sz) * 2 - 1
                    v := ((py + (sy + 0.5) / ss) / sz) * 2 - 1
                    if (u * u + v * v <= 0.9025) {
                        inC += 1
                        if MicGlyph(u, v)
                            inG += 1
                    }
                }
            }
            if (inC = 0)
                continue
            gf := inG / inC
            o := 40 + (row * sz + px) * 4
            NumPut("uchar", Round(cb * (1 - gf) + 255 * gf), "uchar", Round(cg * (1 - gf) + 255 * gf), "uchar", Round(cr * (1 - gf) + 255 * gf), "uchar", Round(255 * inC / (ss * ss)), img, o)
        }
    }
    return img
}

MicGlyph(u, v) {
    if (Abs(u) <= 0.2 && v >= -0.38 && v <= -0.02)
        return true
    if (u * u + (v + 0.38) * (v + 0.38) <= 0.04)
        return true
    if (u * u + (v + 0.02) * (v + 0.02) <= 0.04)
        return true
    d := Sqrt(u * u + (v + 0.02) * (v + 0.02))
    if (v >= -0.02 && d >= 0.33 && d <= 0.42)
        return true
    if (Abs(u) <= 0.04 && v >= 0.38 && v <= 0.58)
        return true
    if (Abs(u) <= 0.22 && v >= 0.55 && v <= 0.64)
        return true
    return false
}

TrayToggleMic(*) {
    global cfgOn
    cfgOn := !cfgOn
    SaveSettings()
    ApplyMicSettings()
}

ApplyMicSettings() {
    MicDestroy()
    if cfgOn {
        if !paused
            MicInit()
        A_TrayMenu.Check("Hiện nút mic nổi")
    } else {
        A_TrayMenu.Uncheck("Hiện nút mic nổi")
    }
}

RunningApps() {
    seen := Map()
    for h in WinGetList() {
        try {
            if (WinGetTitle(h) = "" || !(WinGetStyle(h) & 0x10000000))
                continue
            pn := WinGetProcessName(h)
            if (pn != "" && !seen.Has(StrLower(pn)))
                seen[StrLower(pn)] := pn
        }
    }
    arr := []
    for k, v in seen
        arr.Push(v)
    return arr
}

ShowSettings(tabNo := 1) {
    global settingsGui
    if settingsGui {
        settingsGui.Show()
        return
    }
    if (activeKey != "") {
        try Hotkey(activeKey, "Off")
    }
    g := Gui("+AlwaysOnTop", "Cài đặt VoiceToApp Rev6.2 - " APP_NAME)
    g.SetFont("s10")
    settingsGui := g
    tabs := g.Add("Tab3", "w510 h640", ["Vị trí nút", "Phím tắt & Chung", "Nút mic nổi"])

    ; ===== The 1: dieu khien & vi tri nut =====
    curMode := ReadAppControlMode()
    curMicKey := ReadAppMicKey()
    curInKey := ReadAppInputKey()
    g.Add("Text", "w480", "Chế độ điều khiển " APP_NAME ":")
    ddlMode := g.Add("DropDownList", "w480 Choose" (curMode = "hotkey" ? 2 : 1), ["Bấm theo tọa độ (mặc định - dùng được cho mọi app)", "Dùng phím tắt của app (không cần tọa độ, không dời cửa sổ)"])
    g.Add("Text", "xm+12 y+8 w185", "Phím bật/tắt mic trong " APP_NAME ":")
    hkAppMic := g.Add("Hotkey", "x+6 w130", curMicKey)
    g.Add("Text", "x+10 w140", "(VD: Agy = Ctrl+M)")
    g.Add("Text", "xm+12 y+6 w185", "Phím focus ô nhập (tùy chọn):")
    hkAppIn := g.Add("Hotkey", "x+6 w130", curInKey)
    g.Add("Text", "x+10 w140", "(VD: Agy = Ctrl+L)")
    cbAutoLay := g.Add("Checkbox", "xm+12 y+10 w470", "Tự đưa cửa sổ " APP_NAME " về vị trí đã lưu (chỉ áp dụng chế độ tọa độ)")
    cbAutoLay.Value := cfgAutoLayout ? 1 : 0

    g.Add("Text", "xm+12 y+12 w480", "Profile màn hình: " DisplayFriendlyName())
    g.Add("Text", "xm+12 y+4 w480", "Chế độ tọa độ: bấm 'Cài' -> rê chuột lên nút rồi bấm Enter (Esc hủy).")
    g.Add("Text", "xm+12 y+10 w155", "Nút MIC (bật ghi âm)")
    stMic := g.Add("Text", "x+6 w185", CalibStatus("Mic"))
    bMic := g.Add("Button", "x+6 w70", "Cài")
    g.Add("Text", "xm+12 y+8 w155", "Ô NHẬP CHỮ")
    stIn := g.Add("Text", "x+6 w185", CalibStatus("Input"))
    bIn := g.Add("Button", "x+6 w70", "Cài")
    g.Add("Text", "xm+12 y+8 w155", "Nút DỪNG (nếu có)")
    stStop := g.Add("Text", "x+6 w185", CalibStatus("Stop"))
    bStop := g.Add("Button", "x+6 w70", "Cài")
    g.Add("Text", "xm+12 y+6 w480", "Nút DỪNG chỉ hiện khi đang ghi âm. Bỏ qua nếu nút Mic kiêm luôn dừng.")
    bClearStop := g.Add("Button", "xm+12 y+6 w190", "Xóa nút DỪNG đã cài")
    bResetProf := g.Add("Button", "x+10 w220", "Xóa profile màn hình này")
    bArr := g.Add("Button", "xm+12 y+10 w250", "Đưa " APP_NAME " về vị trí đã lưu")
    bPickWin := g.Add("Button", "x+10 w210", "Chọn cửa sổ " APP_NAME "...")
    savedW := ReadBIni("WinW", "")
    savedH := ReadBIni("WinH", "")
    pinNote := pinnedHwnd ? " | Đang ghim #" pinnedHwnd : " | Tự động chọn cửa sổ"
    stLayout := g.Add("Text", "xm+12 y+6 w480", "Cửa sổ lúc cài: " (savedW != "" ? savedW "x" savedH " px" : "chưa cài") pinNote)

    ; ===== The 2: phim tat & chung =====
    tabs.UseTab(2)
    cbKey := g.Add("Checkbox", "w470", "Dùng phím tắt bật/tắt ghi âm")
    cbKey.Value := cfgKeyOn ? 1 : 0
    g.Add("Text", "xm+12 y+10 w200", "Phím tắt (bấm tổ hợp phím):")
    hkc := g.Add("Hotkey", "x+0 w200", cfgKey)
    cbKeepClip := g.Add("Checkbox", "xm+12 y+14 w470", "Bảo toàn clipboard gốc sau khi dán chữ xong")
    cbKeepClip.Value := cfgKeepClip ? 1 : 0
    cbBeep := g.Add("Checkbox", "xm+12 y+8 w470", "Phát tiếng bíp khi bật/dừng ghi âm")
    cbBeep.Value := cfgBeep ? 1 : 0
    g.Add("Text", "xm+12 y+12 w470", "Bấm TRÁI một lần vào biểu tượng ở khay hệ thống để TẠM DỪNG (biểu tượng ĐỎ), bấm lần nữa để TIẾP TỤC. Chuột phải để đổi ứng dụng B (Agy/Claude/Gemini/GPT).")
    g.Add("Text", "xm+12 y+8 w470", "Lưu ý Word: F8 và Ctrl+Shift+F8..F12 trùng lệnh của Word; nếu hay xung đột, bỏ tick phím tắt và dùng nút mic nổi.")
    bInfo := g.Add("Button", "xm+12 y+16 w380", "Xem thông tin cửa sổ dưới con trỏ (sau 3 giây)")
    g.Add("Text", "xm+12 y+6 w470", "(Dùng để xem tên tiến trình/tiêu đề và kiểm tra nhận diện ô nhập chữ.)")

    ; ===== The 3: nut mic noi =====
    tabs.UseTab(3)
    cbOn := g.Add("Checkbox", "w470", "Hiện nút mic nổi khi bấm vào ô nhập chữ")
    cbOn.Value := cfgOn ? 1 : 0
    cbUia := g.Add("Checkbox", "xm+12 y+8 w470", "Dùng UI Automation để nhận biết ô nhập (chính xác hơn; tắt nếu thấy chậm)")
    cbUia.Value := cfgUia ? 1 : 0
    cbAnchor := g.Add("Checkbox", "xm+12 y+8 w470", "Neo nút mic ở góc phải trên ô nhập (thay vì cạnh con trỏ chuột)")
    cbAnchor.Value := cfgAnchorBox ? 1 : 0
    g.Add("Text", "xm+12 y+12 w210", "Kích thước nút mic (16-80):")
    edSize := g.Add("Edit", "x+0 w70 Number", cfgSize)
    g.Add("Text", "xm+12 y+8 w210", "Chu kỳ nhấp nháy (150-2000 ms):")
    edBlink := g.Add("Edit", "x+0 w70 Number", cfgBlink)
    g.Add("Text", "xm+12 y+12 w470", "Ứng dụng loại trừ (không hiện nút mic khi bấm vào ô nhập của chúng):")
    lb := g.Add("ListBox", "xm+12 w470 r5")
    for item in exclList
        lb.Add([item])
    bDel := g.Add("Button", "xm+12 w150", "Xóa mục đang chọn")
    g.Add("Text", "xm+12 y+8 w470", "Thêm ứng dụng (chọn từ cửa sổ đang mở hoặc gõ tên tiến trình, ví dụ zalo.exe):")
    cb := g.Add("ComboBox", "xm+12 w340", RunningApps())
    bAdd := g.Add("Button", "x+8 w110", "Thêm")

    tabs.UseTab()
    bSave := g.Add("Button", "xm y+14 w120 Default", "Lưu")
    bClose := g.Add("Button", "x+8 w120", "Đóng")
    tabs.Choose(tabNo)

    DelSel(*) {
        i := lb.Value
        if i
            lb.Delete(i)
    }
    AddApp(*) {
        t := Trim(cb.Text)
        if (t = "")
            return
        if (StrLen(t) < 4 || SubStr(StrLower(t), -4) != ".exe")
            t .= ".exe"
        n := NormApp(t)
        for old in ControlGetItems(lb) {
            if (NormApp(old) = n)
                return
        }
        lb.Add([t])
        cb.Text := ""
    }
    Collect(*) {
        global cfgBeep, cfgKeepClip, cfgAutoLayout, cfgOn, cfgUia, cfgAnchorBox, cfgSize, cfgBlink, exclList, cfgKeyOn, cfgKey
        ctrlMode := (ddlMode.Value = 2) ? "hotkey" : "coord"
        WriteAppMode(ctrlMode, hkAppMic.Value, hkAppIn.Value)
        cfgAutoLayout := (cbAutoLay.Value = 1)
        cfgBeep := (cbBeep.Value = 1)
        cfgKeepClip := (cbKeepClip.Value = 1)
        cfgOn := (cbOn.Value = 1)
        cfgUia := (cbUia.Value = 1)
        cfgAnchorBox := (cbAnchor.Value = 1)
        cfgSize := Max(16, Min(80, edSize.Value != "" ? Integer(edSize.Value) : MIC_SIZE))
        cfgBlink := Max(150, Min(2000, edBlink.Value != "" ? Integer(edBlink.Value) : MIC_BLINK_MS))
        exclList := ControlGetItems(lb)
        cfgKeyOn := (cbKey.Value = 1)
        cfgKey := hkc.Value
        SaveSettings()
        ApplyMicSettings()
    }
    CloseWin(*) {
        global settingsGui
        g.Destroy()
        settingsGui := 0
        ApplyToggleKey()
    }
    SaveAll(*) {
        Collect()
        CloseWin()
        Tip("Đã lưu cài đặt.", 2000)
    }
    CalibBtn(name, *) {
        Collect()
        CloseWin()
        StartCalib(name)
    }
    ClearStop(*) {
        DeleteBIni("StopX")
        DeleteBIni("StopY")
        stStop.Text := CalibStatus("Stop")
    }
    ResetProfile(*) {
        sec := LayoutSection()
        try IniDelete(ini, sec)
        stMic.Text := CalibStatus("Mic")
        stIn.Text := CalibStatus("Input")
        stStop.Text := CalibStatus("Stop")
        stLayout.Text := "Cửa sổ lúc cài: chưa cài" pinNote
        WriteLog("Xoa profile man hinh " sec)
        Tip("Đã xóa profile màn hình này.", 2500)
    }
    ArrBtn(*) {
        Collect()
        CloseWin()
        ArrangeNow()
    }
    PickBtn(*) {
        Collect()
        CloseWin()
        SelectBWindow()
    }
    InfoBtn(*) {
        Collect()
        CloseWin()
        WinInfoLater()
    }
    bMic.OnEvent("Click", CalibBtn.Bind("Mic"))
    bIn.OnEvent("Click", CalibBtn.Bind("Input"))
    bStop.OnEvent("Click", CalibBtn.Bind("Stop"))
    bClearStop.OnEvent("Click", ClearStop)
    bResetProf.OnEvent("Click", ResetProfile)
    bArr.OnEvent("Click", ArrBtn)
    bPickWin.OnEvent("Click", PickBtn)
    bInfo.OnEvent("Click", InfoBtn)
    bDel.OnEvent("Click", DelSel)
    bAdd.OnEvent("Click", AddApp)
    bSave.OnEvent("Click", SaveAll)
    bClose.OnEvent("Click", CloseWin)
    g.OnEvent("Close", CloseWin)
    g.OnEvent("Escape", CloseWin)
    g.Show()
}

; ---------- LUONG BAT / DUNG GHI AM ----------

ToggleVoice() {
    global toggling
    if paused {
        Tip("VoiceToApp đang tạm dừng. Bấm trái biểu tượng khay để tiếp tục.", 3000)
        return
    }
    if toggling
        return
    toggling := true
    try {
        ToggleCore()
    } finally {
        toggling := false
    }
}

RestoreClip(savedClip) {
    if (cfgKeepClip && IsObject(savedClip)) {
        try A_Clipboard := savedClip
    }
}

ToggleCore() {
    global recording, targetA, bProc
    t0 := A_TickCount
    bHwnd := FindB()
    if !bHwnd {
        Tip("Không tìm thấy cửa sổ " APP_NAME ". Hãy mở trước (Cài đặt > Phím tắt & Chung > Xem thông tin cửa sổ).", 4000)
        WriteLog("Toggle that bai: khong tim thay cua so " APP_NAME)
        return
    }
    bProc := WinGetProcessName(bHwnd)
    MouseGetPos(&ox, &oy)
    ctrlMode := ReadAppControlMode()
    appMicKey := ReadAppMicKey()
    appInputKey := ReadAppInputKey()

    if (ctrlMode = "hotkey" && appMicKey = "") {
        Tip("Chưa đặt phím bật/tắt mic cho " APP_NAME ". Mở Cài đặt > Vị trí nút.", 4500)
        WriteLog("Toggle that bai: che do phim tat nhung chua dat AppMicKey")
        return
    }

    if !recording {
        ; ---------- BAT MIC ----------
        targetA := WinExist("A")
        if !ActivateWin(bHwnd) {
            Tip("Không đưa được " APP_NAME " lên trên cùng. Chưa bật mic.", 4000)
            WriteLog("BAT that bai: ActivateWin khong dua duoc " APP_NAME " len tren")
            BackToA()
            return
        }
        if (ctrlMode = "hotkey") {
            Sleep FOCUS_DELAY
            if !SendAppKey(appMicKey) {
                Tip("Không gửi được phím bật mic '" appMicKey "'.", 4000)
                WriteLog("BAT that bai: SendAppKey(" appMicKey ") rong")
                BackToA()
                return
            }
        } else {
            if !EnsureLayout(bHwnd) {
                WriteLog("BAT that bai: EnsureLayout khong dat")
                BackToA()
                return
            }
            Sleep FOCUS_DELAY
            if !ClickBtn(bHwnd, "Mic") {
                Tip("Không bấm được nút Mic (bị che hoặc chưa cài đặt).", 4000)
                WriteLog("BAT that bai: ClickBtn(Mic) khong bam duoc")
                BackToA()
                return
            }
        }
        recording := true
        PlayBeep(900)
        ToolTip("Đang ghi âm (" APP_NAME ")... bấm lại nút mic / phím tắt để dừng", 20, 20)
        if RETURN_TO_A {
            Sleep BACK_DELAY
            BackToA()
        }
        SetPos(ox, oy)
        WriteLog("BAT xong" (ctrlMode = "hotkey" ? " (phim tat " appMicKey ")" : "") " sau " (A_TickCount - t0) " ms")
        return
    }

    ; ---------- DUNG VA CHUYEN CHU ----------
    ToolTip()
    if !ActivateWin(bHwnd) {
        Tip("Không đưa được " APP_NAME " lên trên cùng. Mic vẫn bật, bấm lại nút mic.", 4000)
        WriteLog("DUNG that bai: ActivateWin khong dua duoc " APP_NAME " len tren")
        BackToA()
        return
    }
    if (ctrlMode = "hotkey") {
        Sleep FOCUS_DELAY
        SendAppKey(appMicKey)
        recording := false
        t1 := A_TickCount
        Sleep STOP_WAIT
        if !EnsureBInputFocused(bHwnd, appInputKey) {
            Tip("Không focus được vào ô nhập chữ của " APP_NAME ". Không copy.", 4000)
            WriteLog("DUNG loi sau khi gui phim dung: EnsureBInputFocused that bai")
            BackToA()
            return
        }
    } else {
        if !EnsureLayout(bHwnd) {
            WriteLog("DUNG that bai: EnsureLayout khong dat")
            BackToA()
            return
        }
        Sleep FOCUS_DELAY
        stopName := (ReadBIni("StopX", "") != "") ? "Stop" : "Mic"
        if !ClickBtn(bHwnd, stopName) {
            Tip("Không bấm được nút dừng. Mic có thể vẫn bật, bấm lại nút mic.", 4000)
            WriteLog("DUNG that bai: ClickBtn(" stopName ") khong bam duoc")
            BackToA()
            return
        }
        recording := false
        t1 := A_TickCount
        Sleep STOP_WAIT
        if !ClickBtn(bHwnd, "Input") {
            Tip("Không bấm được vào ô nhập chữ của " APP_NAME ". Không copy.", 4000)
            WriteLog("DUNG loi sau khi bam Stop: ClickBtn(Input) khong bam duoc")
            BackToA()
            return
        }
    }
    Sleep 60

    ; Kiem tra focus neu UIA bat: tranh Ctrl+A vao khung hoi thoai chi doc
    if cfgUia {
        probe := UiaProbe()
        if (probe && probe.ctype = 50030 && probe.ro) {
            WriteLog("Canh bao: focus sau ClickBtn(Input) dang o Document read-only, bam lai Input")
            ClickBtn(bHwnd, "Input")
            Sleep 80
        }
    }

    savedClip := cfgKeepClip ? ClipboardAll() : 0
    text := ""
    uiaMode := false
    lastCopyTick := 0

    ; Uu tien doc qua UIA (khong gui phim, khong cham clipboard, tranh kich hoat STranslate/Ctrl+C kep)
    ; Neu khong doc duoc qua UIA thi dung Ctrl+A roi Ctrl+Insert (du phong Ctrl+C cach >550ms)
    Loop MAX_POLL {
        if !BIsActive(bHwnd) {
            actHwnd := WinExist("A")
            actTitle := ""
            try actTitle := WinGetTitle(actHwnd)
            Tip("Cửa sổ đang active không phải " APP_NAME ". Hủy.", 4000)
            WriteLog("DUNG huy: cua so active (#" actHwnd " '" actTitle "') khong phai " APP_NAME " (#" bHwnd ")")
            RestoreClip(savedClip)
            BackToA()
            return
        }
        if cfgUia {
            uv := UiaReadFocusedText()
            if (uv != "") {
                if (uv == text) {
                    uiaMode := true
                    break
                }
                text := uv
                uiaMode := true
                Sleep POLL_MS
                continue
            }
        }
        if (A_TickCount - lastCopyTick < 560 && lastCopyTick > 0)
            Sleep (560 - (A_TickCount - lastCopyTick))
        A_Clipboard := ""
        Send "^a"
        Sleep 40
        Send "^{Insert}"
        if !ClipWait(0.22) {
            Send "^c"
            lastCopyTick := A_TickCount
            ClipWait(0.22)
        }
        t := A_Clipboard
        if (t != "" && t == text)
            break
        text := t
        Sleep POLL_MS
    }

    if (text = "") {
        Tip("Không lấy được chữ từ " APP_NAME " (ô nhập trống hoặc chưa dịch xong).", 4000)
        WriteLog("DUNG that bai: text rong sau " MAX_POLL " lan kiem tra (" (A_TickCount - t1) " ms)")
        RestoreClip(savedClip)
        BackToA()
        return
    }

    if (StrLen(text) > MAX_SAFE_CHARS) {
        WriteLog("Canh bao: copy duoc " StrLen(text) " ky tu (> " MAX_SAFE_CHARS "), hoi xac nhan")
        ans := MsgBox("Lấy được " StrLen(text) " ký tự từ " APP_NAME " (rất dài, có thể đã chọn nhầm trang).`nBạn vẫn muốn xóa ô nhập và dán vào cửa sổ đích?", "VoiceToApp - Xác nhận", "YesNo Icon!")
        if (ans != "Yes") {
            WriteLog("Nguoi dung huy dan vi qua dai")
            RestoreClip(savedClip)
            BackToA()
            return
        }
    }

    t2 := A_TickCount
    A_Clipboard := text

    ; Xoa o nhap cua B
    if !BIsActive(bHwnd) {
        actHwnd := WinExist("A")
        actTitle := ""
        try actTitle := WinGetTitle(actHwnd)
        Tip("Cửa sổ " APP_NAME " không còn active. Đã giữ chữ trong clipboard.", 4000)
        WriteLog("DUNG canh bao: mat focus khoi B (#" bHwnd ") sang (#" actHwnd " '" actTitle "') truoc khi xoa o nhap, giu chu trong clipboard")
        return
    }
    Loop 2 {
        Send "^a"
        Sleep 40
        Send "{BackSpace}"
        Sleep 80
    }

    if (targetA && !ActivateWin(targetA)) {
        Tip("Chữ đã nằm trong clipboard, hãy tự bấm Ctrl+V.", 4000)
        WriteLog("DUNG canh bao: khong quay ve duoc cua so A, giu chu trong clipboard (" StrLen(text) " ky tu)")
        return
    }
    Sleep 80
    Send "^v"
    SetPos(ox, oy)
    if cfgKeepClip {
        Sleep PASTE_WAIT
        RestoreClip(savedClip)
    }
    PlayBeep(700)
    WriteLog("DUNG xong sau " (A_TickCount - t0) " ms (cho+copy " (t2 - t1) " ms, " StrLen(text) " ky tu" (uiaMode ? ", uia" : "") ")")
}
