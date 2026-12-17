"""Sinh script VoiceToApp_Rev<so>.ahk thong nhat tu mau chung, co kiem tra trung ten.

Cach dung (tu thu muc 01_REPO_GITHUB):
    python template/generate.py

Tu Rev6.0: bon ung dung B (Agy, Claude, Gemini, GPT) duoc gom vao mot script duy nhat,
chon ung dung qua tham so dong lenh hoac menu khay he thong.

Kiem tra trung ten: AutoHotkey v2 khong cho ten bien trung ten ham (khong phan biet
hoa thuong), ke ca ham dung san. Script se dung neu phat hien trung ten.
"""
import pathlib
import re
import sys

REV = "6.1"

# Danh sach ung dung B -> mau cua so can tim (AutoHotkey WinTitle, khop theo thu tu)
APPS = {
    "Agy": ['"ahk_exe Antigravity.exe"'],
    "Claude": ['"ahk_exe claude.exe"'],
    "Gemini": [
        '"ahk_exe Gemini.exe"',
        '"Gemini ahk_exe chrome.exe"',
        '"Gemini ahk_exe msedge.exe"',
        '"Gemini ahk_exe firefox.exe"',
    ],
    "GPT": [
        '"ahk_exe ChatGPT.exe"',
        '"ChatGPT ahk_exe chrome.exe"',
        '"ChatGPT ahk_exe msedge.exe"',
        '"ChatGPT ahk_exe firefox.exe"',
    ],
}

# Ham/lop dung san cua AutoHotkey v2 hay gap
BUILTINS = set("""
abs acos asin atan blockinput callbackcreate callbackfree caretgetpos ceil chr click clipwait
clipboardall comcall comobject comvalue controlclick controlfocus controlgetfocus controlgetitems
controlgettext controlsend controlsettext coordmode cos critical dateadd datediff
detecthiddentext detecthiddenwindows dircopy dircreate dirdelete direxist dirmove dirselect dllcall
download drivegetcapacity edit envget envset exit exitapp exp filecopy filedelete fileexist
fileappend filegetsize fileinstall filemove fileopen fileread filerecycle fileselect float floor
format formattime getkeyname getkeystate hasmethod hasprop hotif hotifwinactive hotkey hotstring
imagesearch inidelete iniread iniwrite inputbox inputhook instr integer isobject isset keywait
listhotkeys listlines listvars loadpicture log ln map max menu menubar min mod monitorget
monitorgetcount monitorgetname monitorgetprimary monitorgetworkarea mouseclick mouseclickdrag
mousegetpos mousemove msgbox number numget numput objaddref objbindmethod objrelease
onclipboardchange onerror onexit onmessage ord outputdebug pause persistent pixelgetcolor
pixelsearch postmessage processclose processexist processgetname processwait random regdelete
regread regwrite reload round run runas runwait send sendevent sendinput sendlevel sendmessage
sendmode sendplay sendtext setcapslockstate setcontroldelay setdefaultmousespeed setkeydelay
setmousedelay setnumlockstate setscrolllockstate settimer settitlematchmode setwindelay
setworkingdir shutdown sin sleep sort soundbeep soundplay splitpath sqrt strcompare strget
string strlen strlower strptr strput strreplace strsplit strtitle strupper substr suspend sysget
tan thread tooltip traytip trim type winactivate winactive winclose winexist wingetclass
wingetclientpos wingetcount wingetexstyle wingetid wingetlist wingetminmax wingetpid wingetpos
wingetprocessname wingetprocesspath wingetstyle wingettext wingettitle winhide winkill
winmaximize winminimize winmove winrestore winsetalwaysontop winsetexstyle winsetstyle
winsettitle winshow winwait winwaitactive winwaitclose array buffer class error file func gui
object oserror any
""".split())

KEYWORDS = {"if", "while", "for", "loop", "switch", "catch", "try", "else", "until", "finally"}


def strip_comment(line):
    return re.sub(r'(^|\s);.*$', '', line)


def lint(text, label):
    problems = []
    lines = text.splitlines()
    funcs = {}
    for i, raw in enumerate(lines, 1):
        m = re.match(r'^([A-Za-z_]\w*)\s*\(([^\n]*)\)\s*\{\s*$', strip_comment(raw))
        if m and m.group(1).lower() not in KEYWORDS:
            funcs[m.group(1).lower()] = i
    names = []
    for i, raw in enumerate(lines, 1):
        code = strip_comment(raw)
        m = re.match(r'^([A-Za-z_]\w*)\s*\(([^\n]*)\)\s*\{\s*$', code)
        if m and m.group(1).lower() not in KEYWORDS:
            for prm in m.group(2).split(","):
                prm = prm.strip().lstrip("&").rstrip("*").split(":=")[0].strip()
                if re.fullmatch(r'[A-Za-z_]\w*', prm):
                    names.append((prm, i, "tham so"))
        for mm in re.finditer(r'(?<![\w.&])([A-Za-z_]\w*)\s*(?::=|\+=|-=|\.=)', code):
            names.append((mm.group(1), i, "bien gan gia tri"))
        code_without_strings = re.sub(r""" "(?:`.|[^"`])*" | '(?:`.|[^'`])*' """, "", code, flags=re.VERBOSE)
        for mm in re.finditer(r'&([A-Za-z_]\w*)', code_without_strings):
            names.append((mm.group(1), i, "bien dau ra"))
        mm = re.match(r'^\s*(?:global|local|static)\s+(.*)$', code)
        if mm:
            for part in mm.group(1).split(","):
                nm = part.split(":=")[0].strip()
                if re.fullmatch(r'[A-Za-z_]\w*', nm):
                    names.append((nm, i, "khai bao bien"))
        mm = re.search(r'\bfor\s+([A-Za-z_]\w*)(?:\s*,\s*([A-Za-z_]\w*))?\s+in\b', code, re.I)
        if mm:
            for g in mm.groups():
                if g:
                    names.append((g, i, "bien vong for"))
    for nm, i, kind in names:
        low = nm.lower()
        if low in funcs:
            problems.append(f"{label}: dong {i}: {kind} '{nm}' trung ten ham '{nm}' (dong {funcs[low]})")
        elif low in BUILTINS:
            problems.append(f"{label}: dong {i}: {kind} '{nm}' trung ten ham/lop dung san cua AutoHotkey")
    for nm, i in funcs.items():
        if nm in BUILTINS:
            problems.append(f"{label}: dong {i}: ham tu viet '{nm}' trung ten ham dung san cua AutoHotkey")
    return problems


def build_apps_map():
    lines = ["Map("]
    items = list(APPS.items())
    for idx, (app, candidates) in enumerate(items):
        comma = "," if idx < len(items) - 1 else ""
        lines.append(f'    "{app}", [' + ", ".join(candidates) + f']{comma}')
    lines.append(")")
    return "\n".join(lines)


def main():
    here = pathlib.Path(__file__).resolve().parent
    out_dir = here.parent
    template = (here / "VoiceToApp_template.ahk").read_text(encoding="utf-8-sig")
    text = (
        template.replace("@@REV@@", REV)
        .replace("@@APPS_MAP@@", build_apps_map())
    )
    assert "@@" not in text, "con placeholder chua thay"
    problems = lint(text, f"VoiceToApp_Rev{REV}")
    if problems:
        print("PHAT HIEN TRUNG TEN, khong ghi file:")
        for p in sorted(set(problems)):
            print("  -", p)
        sys.exit(1)
    target = out_dir / f"VoiceToApp_Rev{REV}.ahk"
    target.write_text(text, encoding="utf-8-sig", newline="\n")
    print("Da tao", target.name)
    print("Kiem tra trung ten: dat")


if __name__ == "__main__":
    main()
