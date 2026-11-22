#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

; -----------------------------------------------------------------------------
; Window Transparency Manager (AutoHotkey v2.0)
; - Saves/restores active window transparency via “transparency.ini”
; - Ctrl+Shift+Alt + Wheel Up:   +5 transparency (max 255)
; - Ctrl+Shift+Alt + Wheel Down: –5 transparency (min 1)
;
; File:
; • transparency.ini: Last-used transparency (1–255)
;
; Functions:
; • RestoreTransparency():
;     • If “transparency.ini” has a valid number, apply it
;     • Else use defaultTransparency (255)
; • AdjustTransparency(step):
;     • Get current transparency (fallback to default if invalid)
;     • newTransparency = clamp(current + step, 1, 255)
;     • Apply newTransparency and save to “transparency.ini”
; -----------------------------------------------------------------------------

transparencyFile := A_ScriptDir "\transparency.ini"
defaultTransparency := 255  ; Set default transparency to 255

; Every WinSetTransparent/WinGetTransparent below is wrapped in try: an elevated
; active window (e.g. an admin WT tab at logon) rejects them with error 5 (UIPI),
; and there may be no active window at all right after logon.

RestoreTransparency() {
    if FileExist(transparencyFile) {
        savedTransparency := Trim(FileRead(transparencyFile))  ; Read & trim spaces/newlines
        if (savedTransparency != "" && savedTransparency Is Number) {
            try WinSetTransparent(savedTransparency + 0, "A")
            OutputDebug("Restored Transparency: " savedTransparency)
            return
        }
    }
    ; If no valid saved transparency, set to default (240)
    try WinSetTransparent(defaultTransparency, "A")
    OutputDebug("No saved transparency. Setting default: " defaultTransparency)
}

AdjustTransparency(step) {
    try currentTransparency := WinGetTransparent("A")
    catch
        return
    OutputDebug("Current Transparency: " currentTransparency)

    if (currentTransparency = "" || !IsNumber(currentTransparency))  ; Handle empty/invalid values
        currentTransparency := defaultTransparency  ; Use default 240 if needed

    newTransparency := Max(1, Min(currentTransparency + step, 255))  ; Keep in range 1-255
    try WinSetTransparent(newTransparency, "A")
    catch
        return  ; don't persist a value that was never applied

    FileDelete transparencyFile
    FileAppend newTransparency, transparencyFile  ; Save new transparency
    OutputDebug("New Transparency: " newTransparency)
}

^+!WheelUp:: AdjustTransparency(5)   ; Increase transparency
^+!WheelDown:: AdjustTransparency(-5)  ; Decrease transparency

RestoreTransparency()  ; Restore saved
