#Requires AutoHotkey v2.0
#SingleInstance Force
; Win+V two-level chord: JBS control shortcut — coauthored w/ Claude

DEBUG_MODE := false
if DEBUG_MODE {
    try TraySetIcon("D:\YandexDisk\images\Icons\autohotkey-red.ico")
    try FileDelete(A_ScriptDir "\debug.log")
} else
    A_IconHidden := true
A_IconTip := "jbs_view — JBS wallpaper control chord"

DebugLog(msg) {
    global DEBUG_MODE
    if !DEBUG_MODE
        return
    try FileAppend(FormatTime(, "HH:mm:ss") " " msg "`n", A_ScriptDir "\debug.log")
}

; JBS hotkeys from Settings.xml (all use Ctrl+Alt modifier)
JBS_PREV_KEY := "^!l"  ; view previous picture
JBS_CUR_KEY := "^!k"  ; view current picture
JBS_NEXT_KEY := "^!i"  ; next picture
JBS_CLEAR_KEY := "^!p"  ; clear background
JBS_SETTINGS_KEY := "^!o"  ; show settings

CHORD_TIMEOUT := 10    ; seconds; user input wait + matching popup duration
JBS_LOAD_TIMEOUT := 60 ; seconds; total wait while resending the hotkey

g_ih := 0
g_notifLeft := 0
g_notifRight := 0
g_notifTimer := 0
g_poll_label := ""
g_pre_typed := false

; Returns screen-center coords of the leftmost monitor
LeftMonitorCenter(&cx, &cy) {
    leftL := 99999
    loop MonitorGetCount() {
        MonitorGet(A_Index, &L, &T, &R, &B)
        if L < leftL {
            leftL := L
            cx := (L + R) // 2
            cy := (T + B) // 2
        }
    }
}

DismissNotification() {
    global g_notifLeft, g_notifRight, g_notifTimer
    if g_notifTimer
        SetTimer(g_notifTimer, 0)
    if g_notifLeft
        g_notifLeft.Destroy()
    if g_notifRight
        g_notifRight.Destroy()
    g_notifLeft := g_notifRight := g_notifTimer := 0
}

ShowDualNotifications(msg, duration := 1000) {
    global g_notifLeft, g_notifRight, g_notifTimer
    DismissNotification()
    LeftGui := Gui(, "Left"), RightGui := Gui(, "Right")
    for _, g in [LeftGui, RightGui] {
        g.Opt("+AlwaysOnTop -Caption +ToolWindow")
        g.SetFont("s18 w600", "Segoe UI")
        g.BackColor := "2c2c2c"
        g.Add("Text", "cdedede", msg)
    }
    LeftMonitorCenter(&lx, &ly)
    LeftGui.Show("x-99999 y-99999 NoActivate")
    LeftGui.GetPos(, , &gw, &gh)
    LeftGui.Move(lx - gw // 2, ly - gh // 2 - 100)
    RightGui.Show("xCenter y" (A_ScreenHeight // 2 - gh // 2 - 100) " NoActivate")
    g_notifLeft := LeftGui
    g_notifRight := RightGui
    SetTimer(g_notifTimer := () => DismissNotification(), -duration)
}

; Capture one keypress by physical key (layout-independent); mouse/timeout returns ""
; Uses EndKey instead of L1 so Russian/other layouts map to Latin VK names
WaitKey(timeout := 10) {
    global g_ih
    g_ih := InputHook("T" timeout)
    g_ih.KeyOpt("{a}{b}{c}{d}{e}{f}{g}{h}{i}{j}{k}{l}{m}{n}{o}{p}{q}{r}{s}{t}{u}{v}{w}{x}{y}{z}{Escape}{Space}", "ES")
    g_ih.Start()
    g_ih.Wait()
    DebugLog("WaitKey reason=" g_ih.EndReason " endkey=" g_ih.EndKey " input=" g_ih.Input)
    key := (g_ih.EndReason = "EndKey") ? StrLower(g_ih.EndKey) : ""
    g_ih := 0
    return key
}

; Cancel chord on mouse buttons — stops hook, WaitKey returns ""
CancelChord() {
    global g_ih
    if g_ih
        try g_ih.Stop()
}
~LButton:: CancelChord()
~RButton:: CancelChord()
~MButton:: CancelChord()
~XButton1:: CancelChord()
~XButton2:: CancelChord()

_PollPreTyped() {
    global g_ih, g_poll_label, g_pre_typed, JBS_LOAD_TIMEOUT
    if g_pre_typed || !g_ih
        return
    if g_ih.EndReason = "EndKey" {
        g_pre_typed := true
        ShowDualNotifications("queued: " g_poll_label " → " (StrLower(g_ih.EndKey) = "a" ? "left" : "right"), (JBS_LOAD_TIMEOUT + 5) * 1000)
    }
}

; WinForms ClassNN suffix (e.g. ".app.0.2bf8098_r6_ad11") varies per build, so match by substring
FindListView(win) {
    for c in WinGetControls(win)
        if InStr(c, "SysListView32")
            return c
    throw Error("ListView not found")
}

; Opens JBS dialog, waits for a/d to pick left/right monitor.
; Hook starts before SendEvent so fast-typed a/d is buffered while JBS loads.
ViewWithMonitor(jbs_key, label) {
    global g_ih, CHORD_TIMEOUT, JBS_LOAD_TIMEOUT, g_poll_label, g_pre_typed
    g_ih := InputHook("T" CHORD_TIMEOUT)
    g_ih.KeyOpt("{a}{d}{Escape}{Space}", "ES")
    g_ih.MinSendLevel := 1  ; ignore our own SendEvent — otherwise the hook eats ^!l and JBS never sees it
    g_ih.Start()
    DebugLog("ViewWithMonitor label=" label " hook_started")
    t0 := A_TickCount
    SendEvent jbs_key
    ShowDualNotifications("a=left   d=right", CHORD_TIMEOUT * 1000)

    g_poll_label := label
    g_pre_typed := false
    SetTimer(_PollPreTyped, 100)

    ; Fallback resend in case JBS misses the hotkey (real 2026-11-18 cause was our own hook eating ^!l — see MinSendLevel)
    found := false
    deadline := A_TickCount + JBS_LOAD_TIMEOUT * 1000
    while A_TickCount < deadline {
        if WinWait("Select Background", , 3) {
            found := true
            break
        }
        DebugLog("ViewWithMonitor label=" label " resend_hotkey")
        SendEvent jbs_key
    }
    if !found {
        SetTimer(_PollPreTyped, 0)
        try g_ih.Stop()
        g_ih := 0
        DismissNotification()
        DebugLog("ViewWithMonitor label=" label " dialog_not_found")
        ShowDualNotifications("JBS dialog not found")
        return
    }
    SetTimer(_PollPreTyped, 0)
    DebugLog("ViewWithMonitor label=" label " dialog_found after_ms=" (A_TickCount - t0) " hook_reason=" g_ih.EndReason)
    SetWinDelay -1
    WinActivate "Select Background"
    ; JBS busy (photo scan) delays the dialog past the key window — re-arm instead of aborting
    if g_ih.EndReason = "Timeout" {
        g_ih := InputHook("T" CHORD_TIMEOUT)
        g_ih.KeyOpt("{a}{d}{Escape}{Space}", "ES")
        g_ih.MinSendLevel := 1  ; ignore our own SendEvent — otherwise the hook eats ^!l and JBS never sees it
        g_ih.Start()
        ShowDualNotifications("a=left   d=right", CHORD_TIMEOUT * 1000)
        DebugLog("ViewWithMonitor label=" label " hook_rearmed")
    }
    g_ih.Wait()
    key := (g_ih.EndReason = "EndKey") ? StrLower(g_ih.EndKey) : ""
    g_ih := 0
    DismissNotification()
    DebugLog("ViewWithMonitor label=" label " key=" key)
    if key != "a" && key != "d" {
        ShowDualNotifications("JBS abort")
        return
    }
    WinActivate "Select Background"
    ; JBS 6.2+ dropped the ListView from the Tab order, so focus it directly.
    ; Item order: first = left monitor, second = right.
    try {
        ControlFocus FindListView("Select Background"), "Select Background"
        SendEvent (key = "a") ? "{Home}" : "{Home}{Right}"
        Sleep 50
        ControlClick "OK", "Select Background"
    } catch as e {
        DebugLog("ViewWithMonitor select_failed err=" e.Message)
        ShowDualNotifications("JBS select failed")
        return
    }
    ; A resend racing the first press can spawn a second dialog — close the stray
    if WinWait("Select Background", , 1) {
        DebugLog("ViewWithMonitor label=" label " closed_duplicate_dialog")
        WinClose "Select Background"
    }
    ShowDualNotifications("JBS " label " " (key = "a" ? "left" : "right"))
}

; Win+V → first chord → action
;   a  view prev    (then a/d for monitor)
;   s  view cur     (then a/d for monitor)
;   d  next pic
;   c  clear bg
;   b  settings
#HotIf !WinActive("ahk_exe overwatch.exe")
#v:: {
    global JBS_PREV_KEY, JBS_CUR_KEY, JBS_NEXT_KEY, JBS_CLEAR_KEY, JBS_SETTINGS_KEY
    ; Windows silently drops slow LL hooks (lag, sleep/resume) — #v still fires via RegisterHotkey,
    ; but InputHook goes deaf and every chord times out as "JBS abort". Force-reinstall each time.
    InstallKeybdHook(true, true)
    InstallMouseHook(true, true)
    ; The fresh hook never saw Win go down, so it won't mask the Win-up and Start opens — mask it here
    SendEvent "{Blind}{vkE8}"
    DebugLog("#v chord_start")
    ShowDualNotifications("a - view prev`ns - view cur`nd - next`nc - clear`nb - settings", CHORD_TIMEOUT * 1000)
    key := WaitKey(CHORD_TIMEOUT)
    DismissNotification()
    DebugLog("#v chord_key=" key)
    switch key {
        case "a": ViewWithMonitor(JBS_PREV_KEY, "prev")
        case "s": ViewWithMonitor(JBS_CUR_KEY, "cur")
        case "d":
            SendEvent JBS_NEXT_KEY
            ShowDualNotifications("JBS next")
        case "c":
            SendEvent JBS_CLEAR_KEY
            ShowDualNotifications("JBS clearing bg")
        case "b":
            SendEvent JBS_SETTINGS_KEY
            ShowDualNotifications("JBS settings")
        default:
            ShowDualNotifications("JBS abort")
    }
}
#HotIf WinActive("ahk_exe overwatch.exe")
#v:: ShowDualNotifications("win+v game-mode blocked")
#HotIf
