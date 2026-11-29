#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn All, OutputDebug   ; never block the script with a modal warning dialog
; VLC playlist navigation — coauthored w/ Fana

;------------------------------------------------------------------------------
; What this does (VLC 3.x Qt, Windows)
;   '1'  (physical key, layout-independent)
;        press 1  -> exit fullscreen if needed -> show interface -> open playlist
;                     -> move keyboard focus INTO the playlist (no mouse needed)
;        press 1 again -> close playlist -> minimal interface -> back to
;                     fullscreen if that was the state before
;   W A S D  -> Up / Left / Down / Right, Space -> Enter, but ONLY while the
;               playlist panel (StandardPLPanelClassWindow) holds keyboard focus
;
; Why the focus dance: VLC's Qt playlist is a native child window and Ctrl+L
; does not move Win32 keyboard focus there, so keys would keep going to the
; video widget ('a' = aspect ratio, 's' = stop). AttachThreadInput + SetFocus
; on the panel does move focus (verified: Down moves the playlist cursor while
; the video keeps playing). Plain SetFocus, Tab and synthetic clicks do not.
;
; State detection uses real windows, not guessed toggles:
;   playlist open   = StandardPLPanelClassWindow visible
;   full interface  = QMenuBarClassWindow visible  (hidden in minimal/fullscreen)
;   fullscreen      = main window has no WS_CAPTION
;------------------------------------------------------------------------------

DEBUG_MODE := false
if DEBUG_MODE {
    try TraySetIcon("D:\YandexDisk\images\Icons\autohotkey-red.ico")
    try FileDelete(A_ScriptDir "\vlc_playlist_nav.log")
} else
    try TraySetIcon("D:\YandexDisk\images\Icons\clapperboard.ico")
A_IconTip := "vlc_playlist_nav — '1' playlist toggle, WASD in playlist"

PANEL_TEXT := "StandardPLPanelClassWindow"
MENUBAR_TEXT := "QMenuBarClassWindow"
VIDEO_TEXT := "VideoWidgetClassWindow"
SEARCH_TEXT := "SearchLineEditClassWindow"
LOCATION_TEXT := "LocationBarClassWindow"
WS_CAPTION := 0x00C00000
STEP_DELAY := 50     ; ms between the f / ^h / ^l steps — a rhythm, not a state wait

g_layer := true      ; WASD layer kill switch (tray menu)
g_wasFull := false   ; player was fullscreen before '1' opened the playlist
g_plSeen := false    ; playlist visibility on the previous watchdog tick
g_clickSide := ""    ; "" = no click since the playlist opened, else "pl" or "video"
g_notifLeft := 0
g_notifRight := 0
g_notifTimer := 0

DebugLog(msg) {
    global DEBUG_MODE
    if !DEBUG_MODE
        return
    try FileAppend(FormatTime(, "HH:mm:ss") " " msg "`n", A_ScriptDir "\vlc_playlist_nav.log")
}

;------------------------------------------------------------------------------
; Notifications (same pattern as jbs_view.ahk / yandex_music_remap.ahk)
;------------------------------------------------------------------------------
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

;------------------------------------------------------------------------------
; Window plumbing
;------------------------------------------------------------------------------
WText(h) {
    buf := Buffer(1024, 0)
    DllCall("GetWindowTextW", "Ptr", h, "Ptr", buf, "Int", 512)
    return StrGet(buf, "UTF-16")
}

g_findWant := "", g_findHit := 0

_FindCB(h, l) {
    global g_findWant, g_findHit
    if (WText(h) = g_findWant)
        g_findHit := h
    return 1
}

; Qt renders every widget as a native child window whose title is the widget
; class name, e.g. "StandardPLPanelClassWindow" — that makes them findable.
FindChild(parent, name) {
    global g_findWant, g_findHit
    if !parent
        return 0
    g_findWant := name, g_findHit := 0
    cb := CallbackCreate(_FindCB, "F", 2)
    DllCall("EnumChildWindows", "Ptr", parent, "Ptr", cb, "Ptr", 0)
    CallbackFree(cb)
    return g_findHit
}

Visible(h) => h ? DllCall("IsWindowVisible", "Ptr", h, "Int") : 0

; Is the screen point inside this widget window? Qt exposes each widget as a real
; window, so its rect is exact — no guessing from the panel geometry.
InRect(hwnd, mx, my) {
    if !hwnd || !Visible(hwnd)
        return false
    r := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", r)
    x1 := NumGet(r, 0, "Int"), y1 := NumGet(r, 4, "Int")
    x2 := NumGet(r, 8, "Int"), y2 := NumGet(r, 12, "Int")
    return (mx >= x1 && mx < x2 && my >= y1 && my < y2)
}

VlcMain() {
    for _, h in WinGetList("ahk_exe vlc.exe")
        if (WinGetClass("ahk_id " h) = "Qt5QWindowIcon" && InStr(WinGetTitle("ahk_id " h), "VLC media player"))
            return h
    return 0
}

; Only the player window counts: Preferences, Adjustments and other VLC dialogs are
; separate top-level windows and must keep every key (their search fields included).
VlcMainActive() {
    main := VlcMain()
    return (main && (WinExist("A") = main)) ? true : false
}

; Keyboard focus of the foreground thread — works without any mouse involvement
FocusedHwnd() {
    fg := DllCall("GetForegroundWindow", "Ptr")
    if !fg
        return 0
    gi := Buffer(72, 0)
    NumPut("UInt", 72, gi, 0)
    tid := DllCall("GetWindowThreadProcessId", "Ptr", fg, "UInt", 0, "UInt")
    if !DllCall("GetGUIThreadInfo", "UInt", tid, "Ptr", gi)
        return 0
    return NumGet(gi, 8 + A_PtrSize, "Ptr")
}

FullUi(main) => Visible(FindChild(main, MENUBAR_TEXT))
PlaylistOpen(main) => Visible(FindChild(main, PANEL_TEXT))

; The playlist HWND survives VLC toggles, so cache it and re-validate cheaply
; SetFocus only works inside one input queue: borrow VLC's, focus, give it back.
; Needed so the playlist window's Qt focus object is the list itself — posted keys
; then land on the list even without any further click.
FocusChild(parent, child) {
    if !parent || !child
        return false
    tid := DllCall("GetWindowThreadProcessId", "Ptr", parent, "UInt", 0, "UInt")
    my := DllCall("GetCurrentThreadId", "UInt")
    DllCall("AttachThreadInput", "UInt", my, "UInt", tid, "Int", 1)
    ok := DllCall("SetFocus", "Ptr", child, "Ptr")
    DllCall("AttachThreadInput", "UInt", my, "UInt", tid, "Int", 0)
    return ok ? true : false
}

g_panel := 0
; A real left click is the only thing that makes the Qt list take the keys and paint
; its rows; a posted click or a bare SetFocus does neither. The cursor is put back
; immediately, so it stays a keyboard-only workflow for the user.
ClickList(main) {
    panel := PanelOf(main)
    if !panel
        return false
    r := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", panel, "Ptr", r)
    px := NumGet(r, 0, "Int"), py := NumGet(r, 4, "Int")
    MouseGetPos(&cx, &cy)
    DllCall("SetCursorPos", "Int", px + 200, "Int", py + 80)   ; first row, not the header
    Sleep 30
    DllCall("mouse_event", "UInt", 0x0002, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)
    Sleep 20
    DllCall("mouse_event", "UInt", 0x0004, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)
    Sleep 30
    DllCall("SetCursorPos", "Int", cx, "Int", cy)
    return true
}

PanelOf(main) {
    global g_panel
    if g_panel && DllCall("IsWindow", "Ptr", g_panel, "Int")
        return g_panel
    g_panel := FindChild(main, PANEL_TEXT)
    return g_panel
}

IsFullscreen(main) {
    style := DllCall("GetWindowLongPtrW", "Ptr", main, "Int", -16, "Ptr")
    return (style & WS_CAPTION) = 0
}

WaitFor(fn, timeout := 2000) {
    end := A_TickCount + timeout
    while (A_TickCount < end) {
        if fn()
            return true
        Sleep 40
    }
    return fn()
}


; VLC's own shortcuts are handled by the video widget window, not by the main window,
; so while the playlist holds focus they are dead. Posting the key into that widget
; revives them without moving focus away from the list.
Fwd(vk, sc, hk) {
    global g_layer
    main := WinExist("A")
    if g_layer && PanelTargeted()
    {
        vid := FindChild(VlcMain(), VIDEO_TEXT)
        if vid
        {
            lp := 1 | (sc << 16)
            DllCall("PostMessageW", "Ptr", vid, "UInt", 0x0100, "Ptr", vk, "Ptr", lp)
            DllCall("PostMessageW", "Ptr", vid, "UInt", 0x0101, "Ptr", vk, "Ptr", lp | 0xC0000000)
            DebugLog("fwd -> video widget " hk)
            return
        }
    }
    SendEvent("{Blind}{" hk "}")
}

;------------------------------------------------------------------------------
; Playlist toggle
;------------------------------------------------------------------------------
OpenPlaylist(main) {
    global g_wasFull, g_clickSide
    t0 := A_TickCount
    g_wasFull := IsFullscreen(main)
    DebugLog("open: wasFullscreen=" g_wasFull)
    if g_wasFull {
        Send "f"                      ; leave fullscreen so the interface exists
        WaitFor(() => FullUi(main), 300)   ; short grace, never a multi-second stall
        DebugLog("open: fullscreen exit +" (A_TickCount - t0) "ms")
        Sleep STEP_DELAY
    }
    if !FullUi(main) {
        Send "^h"                     ; minimal -> full interface
        WaitFor(() => FullUi(main), 300)
        DebugLog("open: ^h +" (A_TickCount - t0) "ms")
        Sleep STEP_DELAY
    }
    Send "^l"                         ; toggle playlist on
    Sleep STEP_DELAY
    panel := PanelOf(main)
    g_clickSide := "pl"               ; layer is live immediately, no click needed
    ClickList(main)                   ; real click: gives the list the keys, paints rows
    DebugLog("open: done +" (A_TickCount - t0) "ms")
    ShowDualNotifications("vlc: playlist on")
}

ClosePlaylist(main) {
    global g_wasFull
    Send "^l"                         ; toggle playlist off
    Sleep STEP_DELAY
    if FullUi(main) {
        Send "^h"                     ; full interface -> minimal
        Sleep STEP_DELAY
    }
    if g_wasFull {
        Send "f"                      ; back to fullscreen
        g_wasFull := false
    }
    DebugLog("close: full=" FullUi(main) " playlist=" PlaylistOpen(main))
    ShowDualNotifications("vlc: playlist off")
}

TogglePlaylist() {
    main := VlcMain()
    DebugLog("toggle: main=" Format("{:#x}", main) " active=" Format("{:#x}", WinExist("A"))
        . " txtfocus=" TextInputFocused() " focus=[" WText(FocusedHwnd()) "]")
    if !main
        return
    if PlaylistOpen(main)
        ClosePlaylist(main)
    else
        OpenPlaylist(main)
}

;------------------------------------------------------------------------------
; Hotkey gates
;------------------------------------------------------------------------------
; Text fields inside the playlist (search box, path bar) must keep their keys
TextInputFocused() {
    h := FocusedHwnd()
    if !h
        return false
    t := WText(h)
    return InStr(t, "LineEdit") || InStr(t, "LocationBar")
}

; Layer is on while the playlist is open and the last left click inside VLC did not
; land on the video area. Focus is never part of the decision.
PanelTargeted() {
    global g_clickSide
    main := WinExist("A")
    if !main
        return false
    if !Visible(PanelOf(main))
        return false
    return (g_clickSide = "pl")
}

; Layer off -> re-send the physical key so VLC keeps its own shortcut ('s' stops,
; Space pauses). Layer on -> post the arrow straight into the playlist window: a
; real keystroke there is eaten by the panel's source selector, while the posted
; WM_KEYDOWN reaches the list and leaves VLC's own focus and shortcuts alone.
Nav(vk, sc, name, hk) {
    global g_layer
    if !g_layer || TextInputFocused() || !PanelTargeted()
    {
        DebugLog("nav pass-through " hk)
        SendEvent("{Blind}{" hk "}")
        return
    }
    panel := PanelOf(WinExist("A"))
    if !panel
        return
    lp := 1 | (sc << 16)
    DllCall("PostMessageW", "Ptr", panel, "UInt", 0x0100, "Ptr", vk, "Ptr", lp)
    DllCall("PostMessageW", "Ptr", panel, "UInt", 0x0101, "Ptr", vk, "Ptr", lp | 0xC0000000)
    DebugLog("nav -> playlist " name)
}

;------------------------------------------------------------------------------
; Playlist toggle
#HotIf VlcMainActive() && !TextInputFocused()
SC002::TogglePlaylist()               ; physical '1', any layout

#HotIf VlcMainActive()
SC011::Nav(0x26, 0x48, "Up", "sc011")       ; W -> Up
SC01E::Nav(0x25, 0x4B, "Left", "sc01e")     ; A -> Left
SC01F::Nav(0x28, 0x50, "Down", "sc01f")     ; S -> Down
SC020::Nav(0x27, 0x4D, "Right", "sc020")    ; D -> Right
SC039::Nav(0x0D, 0x1C, "Enter", "sc039")    ; Space -> Enter (play selected item)
SC021::Fwd(0x46, 0x21, "sc021")             ; f   -> fullscreen (relayed)
SC032::Fwd(0x4D, 0x32, "sc032")             ; m   -> mute
SC031::Fwd(0x4E, 0x31, "sc031")             ; n   -> next
SC019::Fwd(0x50, 0x19, "sc019")             ; p   -> previous

#HotIf

;------------------------------------------------------------------------------
; Focus watchdog
; Opening the playlist by Ctrl+L or by hand leaves keyboard focus on the video
; widget, where arrows seek and 's' stops playback instead of navigating the list.
; Whenever the playlist is open and VLC itself holds focus, hand focus to it —
; no mouse, and it does not depend on arriving via '1'.
;------------------------------------------------------------------------------
Watchdog() {
    global g_plSeen
    if !VlcMainActive()
    {
        g_plSeen := false
        return
    }
    main := WinExist("A")
    if !main
        return
    open := Visible(PanelOf(main))
    if (open && !g_plSeen)          ; edge only: one grab per playlist opening
    {
        g_clickSide := ""           ; fresh playlist: playlist side until a click lands
        FocusChild(main, PanelOf(main))
    }
    else if !open
        g_clickSide := ""           ; playlist gone: forget the click side
    g_plSeen := open
}

SetTimer(Watchdog, 200)

;------------------------------------------------------------------------------
; Click side: which half of VLC received the last left click
;------------------------------------------------------------------------------
~LButton::NoteClickSide()

; Where the last left click landed decides the layer for the next keys:
;   text  -> search box / location bar: every key goes straight to VLC, so typing works
;   pl    -> playlist list: WASD/Space become arrows/Enter
;   video -> video area: VLC's own shortcuts stay untouched
NoteClickSide() {
    global g_clickSide
    if !VlcMainActive()
        return
    main := WinExist("A")
    panel := PanelOf(main)
    if !Visible(panel)
        return
    MouseGetPos(&mx, &my, &mh)
    inPanel := false
    try {
        WinGetPos(&px, &py, &pw, &ph, "ahk_id " panel)
        inPanel := (mx >= px && mx < px + pw && my >= py && my < py + ph)
    }
    side := "video"
    if inPanel {
        side := "pl"
        ; the search box and the location bar own their keys, so clicking them turns the
        ; layer off entirely; their rects come straight from Qt's widget windows
        if InRect(FindChild(main, SEARCH_TEXT), mx, my) || InRect(FindChild(main, LOCATION_TEXT), mx, my)
            side := "text"
    }
    g_clickSide := side
    DebugLog("click: side=" side " at " mx "," my " under=[" WText(mh) "]")
}

;------------------------------------------------------------------------------
; Tray menu
;------------------------------------------------------------------------------
ToggleLayer(*) {
    global g_layer
    g_layer := !g_layer
    ShowDualNotifications(g_layer ? "vlc: wasd layer on" : "vlc: wasd layer off")
}

A_TrayMenu.Add()
A_TrayMenu.Add("Toggle WASD layer", ToggleLayer)
A_TrayMenu.Add("Show debug log", (*) => Run(DEBUG_MODE ? A_ScriptDir "\vlc_playlist_nav.log" : A_ScriptDir))
