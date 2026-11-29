## AutoHotkey

A collection of my personal AutoHotkey scripts—custom binds I use daily.

---

To get started:

- install [AutoHotkey v2.0](https://www.autohotkey.com/)
- place the `.ahk` files in your preferred scripts folder and run them.
- Each script will create its own settings file (if needed) and register the hotkeys automatically

---

### Autostart

`register_startup_tasks.ps1` registers a logon task that runs `autostart.ahk` 5 s after
logon, ahead of Explorer's slow Startup folder. `autostart.ahk` starts every script in its
list. To autostart a new script, add it to that list.

---

### Quick overview and usage for each:

- **`adjust_window_transparenc.ahk`**

  - **What it does**: Change active window transparency with Ctrl + Shift + Alt + Mouse Wheel.
  - **Usage**:
    - Hover over any window.
    - Press **Ctrl+Shift+Alt + WheelUp** to increase opacity (up to 255).
    - Press **Ctrl+Shift+Alt + WheelDown** to decrease opacity (down to 1).
    - Transparency value is saved in `transparency.ini` so it’s restored on script launch.

- **`search_clipboard_image_yandex.ahk`**

  - **What it does**: Opens Yandex Images and pastes whatever image is in your clipboard.
  - **Usage**:
    - Copy an image (e.g., PrintScreen → select region → Ctrl+C).
    - Press **Win + Y** to automatically open `yandex.ru/images/` and send Ctrl+V.

- **`toggle_telegram_window.ahk`**

  - **What it does**: Cycles Telegram between launched/hidden/active states and shows a notification on both monitors.
  - **Usage**:
    - Press **Win + Q**.
      1. If Telegram is active → hides it, resets transparency, shows “TG hidden to tray.”
      2. If hidden (stored handle exists) → shows & activates it, resets transparency, shows “TG is now active.”
      3. If not running → launches Telegram executable, waits for window, resets transparency, shows “TG is launching.”

- **`toggle_vscode_window.ahk`**
  - **What it does**: Same toggle/notification logic for VS Code (cycles launch/hide/activate).
  - **Usage**:
    - Press **Win + C**.
      1. If VS Code is active → hides it, resets transparency to 240, shows “Code hidden to tray.”
      2. If hidden → shows & activates it, resets transparency to 240, shows “Code is now active.”
      3. If not running → runs VS Code, waits for window, resets transparency, shows “Code is launching.”

- **`vlc_playlist_nav.ahk`**

  - **What it does**: VLC playlist navigation without the mouse. `1` toggles the playlist (dropping out of fullscreen and back into it), and WASD/Space act as arrow keys/Enter inside the playlist.
  - **Usage** (only while VLC is the active window):
    - Press **1** (top row, works in any keyboard layout) -> exits fullscreen if needed, shows the interface, opens the playlist and moves keyboard focus into it.
    - Press **1** again -> closes the playlist, returns to the minimal interface, and back to fullscreen if that is where you started.
    - With the playlist focused: **W/A/S/D** = up/left/down/right, **Space** = Enter (play the selected item). The last left click inside VLC decides which side gets the keys: clicked a playlist row (or opened it with **1**, which clicks the first row for you) -> arrows; clicked the search box or the path bar -> nothing is remapped, so typing works; clicked the video -> VLC's own keys again.
    - While the list holds focus VLC's own shortcuts are muted (the panel is a separate Qt window). The script relays **F** (fullscreen), **M** (mute), **N**/**P** (next/previous) into the video widget, where VLC handles its shortcuts — so those keep working with the playlist open. Tab does **not** hand them back; it stays inside the panel.
    - Tray menu: *Toggle WASD layer* switches the WASD part off; *Show debug log* opens the log.
    - Set `DEBUG_MODE := true` at the top of the script for a red tray icon and a `vlc_playlist_nav.log` next to the script.
