#Requires AutoHotkey v2.0
#NoTrayIcon
; Started at logon by the "Startup 1 AHK" task (register_startup_tasks.ps1).
; Explorer's Startup folder launches items ~30 s apart and only after the Run keys,
; so scripts there came up 4-5 min after boot. Launching from here starts them all at once.

scripts := [
    "adjust_window_transparency.ahk",
    "imageglass_overlay.ahk",
    "jbs_view.ahk",
    "media\media_router.ahk",
    "mouse_layer\mouse_layer.ahk",
    "search_clipboard_image_yandex.ahk",
    "toggle_apps.ahk",
    "vlc_playlist_nav.ahk",
    "yandex_music_remap.ahk"
]

failed := ""
for rel in scripts {
    path := A_ScriptDir "\" rel
    SplitPath(path, , &dir)
    ; Call the v2 exe directly: the UX launcher adds a version-detection hop per script.
    try Run('"' A_AhkPath '" "' path '"', dir)
    catch as e
        failed .= rel ": " e.Message "`n"
}

if failed
    MsgBox("Some autostart scripts failed:`n`n" failed, "autostart.ahk", "Icon!")
