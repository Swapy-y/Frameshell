-- ╭──────────────────────────────────────────────────────────────────────────╮
-- │  Frame - Hyprland config (Lua, Hyprland 0.55 or newer)                    │
-- │                                                                          │
-- │  Lives in  ~/.config/hypr/hyprland.lua                                    │
-- │  The shell lives in  ~/.config/quickshell/frame  (settings: Config.qml)   │
-- ╰──────────────────────────────────────────────────────────────────────────╯
--
-- How to read this file
--   * Every section has a banner like the one above. Lines starting with "--" are comments.
--   * The things you are most likely to change are in the PROGRAMS and SETTINGS sections.
--   * Windows float inside the frame with a strip of wallpaper around them, like the concept:
--         WINDOW_GAP = 15   space around every window and between two windows (SETTINGS below;
--                           the slider "Window gap" in the Settings app, Appearance, once you move it)
--     Border width and corner radius of the windows are NOT set here: both come from the
--     shell's Settings app (Appearance: "Window border", "Corner rounding"; until that one is
--     moved, cornerRadius in the shell's Config.qml), so frame and windows always match (see
--     "BORDER AND CORNERS" below). Change them there; it applies live.
--     A maximized window (SUPER + F) keeps the gap and the rounded corners; F11 covers the whole
--     screen (see FULLSCREEN_LIKE_TILE).
--
-- Main keys (SUPER is the Windows key) - Hyprland's defaults, the full list is in KEYBINDINGS
--   SUPER + R           app launcher               SUPER + Space    app switcher (hold SUPER)
--   SUPER + Q / E / B   terminal / files / browser SUPER + C        close window
--   SUPER + F           maximize                   F11              fullscreen
--   SUPER + H           minimize                   SUPER + V        toggle floating
--   SUPER + arrows      focus                      SUPER + SHIFT + arrows   move window
--   SUPER + Left/Right  at the screen edge they go on to the workspace left / right
--   SUPER + 1…5         workspace                  SUPER + SHIFT + 1…5   move window there
--   SUPER + S           scratchpad                 SUPER + SHIFT + S     move window to it
--   SUPER + Escape      lock                       SUPER + M        log out (asks first)
--   SUPER + CTRL + arrows   wallpaper (Left/Right) and colour theme (Up/Down) switcher
--   SUPER + A           the AI chat; while the AI uses your mouse and keyboard: stop it
--   SUPER + .           emoji picker
--   SUPER + Backspace   hold and talk: speech to text, typed into the focused window when you let go
--   CTRL + S            only with the pointer on the quick note: save a copy of it to a file
--   SUPER + Pause       picture in picture: the window small in the top-right corner, over everything
--                       (SUPER + SHIFT + Pause, or SUPER + Pause with nothing focused: the last one back)


--------------------
---- PROGRAMS   ----
--------------------

local terminal    = "kitty"
local fileManager = "nautilus"
local homeFolder  = fileManager .. " --new-window"               -- "Open home folder": a new window, at home
local browser     = "firefox"
local textEditor  = "gnome-text-editor --new-window"             -- GNOME Text Editor: a new window (not the open one)

local qs          = "qs -c frame"                                -- the Quickshell config named "frame"
local launcher    = qs .. " ipc call launcher toggle"            -- the shell's own app launcher
-- screenshots: the shell's own screenshot screen (modules/Screenshot.qml), started at once with an
-- event on Hyprland's socket; saved to ~/Pictures/Screenshots + copied (scripts/screenshot.sh), a
-- click on the "Screenshot saved" notification shows the file in the file manager
local screenshot      = hl.dsp.event("frameshell-screenshot area")
local screenshot_full = hl.dsp.event("frameshell-screenshot screen")
-- the shell's emoji picker (modules/EmojiPicker.qml)
local emoji_toggle    = hl.dsp.event("frameshell-emoji toggle")
-- the lock screen: the login screen, drawn by Quickshell (hyprlock if that ever fails)
local lockscreen  = 'bash "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/frame/scripts/lock.sh"'
-- log out: the shell asks "Log out?" first, then closes every app and the login screen comes back
-- (scripts/power.sh; run directly when the shell is not running)
local logout      = qs .. ' ipc call ui logout || bash "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/frame/scripts/power.sh" logout'


--------------------
---- SETTINGS   ----
--------------------

-- Space in screen pixels (the unit of rounding and of the shell) between the frame and a window,
-- and between two windows. 0 = windows touch the frame and each other. This is the gap until you
-- move the slider in the shell's Settings app (Appearance, "Window gap", 5 - 20 px): that one is
-- kept in ~/.local/state/frameshell/appearance.json ("windowGap") and counts from then on (read
-- when Hyprland starts, below; a move of the slider applies at once: frameshell_gap).
local WINDOW_GAP = 15

-- What fullscreen (F11, and an app's own fullscreen: a video, a game) looks like.
-- false = real fullscreen: the window covers the whole screen (no frame, notch or bottom bar,
--         no gap, square corners). SUPER + F (maximize) keeps the frame, the gap and the
--         rounded corners.
-- true  = fullscreen never covers the frame: the window fills the window area and keeps the
--         WINDOW_GAP around it and its rounded corners, looking exactly like a single tile
--         (notch, frame and bottom bar stay visible), the same as SUPER + F.
--         The app is still told it is fullscreen, so videos and browsers hide their own UI.
local FULLSCREEN_LIKE_TILE = false

-- Mouse cursor: Simp1e Adw Dark (AUR package xcursor-simp1e-adw-dark, install.sh installs it).
-- The name is the theme's folder in /usr/share/icons. Size 24 = the usual size.
local CURSOR_THEME = "Simp1e-Adw-Dark"
local CURSOR_SIZE  = 24


-------------------------------------------
---- BORDER, CORNERS AND SHADOWS        ----
-------------------------------------------

-- The window border, the window corners and the window shadows use the same settings as the
-- shell. The width of the ring around every window (border_size) is set with a slider in the
-- shell's Settings app (Appearance, "Window border"), which keeps it in
-- ~/.local/state/frameshell/appearance.json ("windowBorder"; 2 until you change it). The
-- others are read from ~/.config/quickshell/frame/Config.qml:
--     cornerRadius   -> rounding    (the window corners - until the Settings app's "Corner
--                                   rounding" slider is moved: appearance.json, "cornerRounding")
--     shadows        -> window shadows on / off (with the shell's own shadows)
--     shadowStrength -> how dark the window shadows are
-- So there is ONE place to change them: the Settings app / Config.qml. Saving Config.qml reloads
-- the shell, and the shell passes the new values straight on to Hyprland (modules/HyprSync.qml),
-- no reload needed; so does a move of the slider. If a file cannot be read, the defaults below
-- are used.
local function shell_setting(name, fallback, kind)       -- kind: "int" (default), "real", "bool"
    kind = kind or "int"
    local ok, value = pcall(function()
        local base = os.getenv("XDG_CONFIG_HOME") or ((os.getenv("HOME") or "") .. "/.config")
        local file = io.open(base .. "/quickshell/frame/Config.qml", "r")
        if not file then
            return nil
        end
        local text = "\n" .. (file:read("a") or "")
        file:close()
        local raw = text:match("\n%s*property%s+" .. kind .. "%s+" .. name .. "%s*:%s*([%w%.%-]+)")
        if kind == "bool" then
            if raw == "true" then
                return true
            elseif raw == "false" then
                return false
            end
            return nil
        end
        return tonumber(raw)
    end)
    if ok and value ~= nil then
        return value
    end
    return fallback
end

-- a number, true / false or a text the shell's Settings app keeps in
-- ~/.local/state/frameshell/<file> (fallback: until it is set there)
local function shell_state(file_name, name, fallback)
    local ok, value = pcall(function()
        local base = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
        local file = io.open(base .. "/frameshell/" .. file_name, "r")
        if not file then
            return nil
        end
        local text = file:read("a") or ""
        file:close()
        if type(fallback) == "string" then
            return text:match('"' .. name .. '"%s*:%s*"([^"]*)"')
        end
        local raw = text:match('"' .. name .. '"%s*:%s*([%w%.%-]+)')
        if raw == "true" then
            return true
        elseif raw == "false" then
            return false
        end
        return tonumber(raw)
    end)
    if ok and value ~= nil and type(value) == type(fallback) then
        return value
    end
    return fallback
end

local WINDOW_BORDER   = shell_state("appearance.json", "windowBorder", 2)
do      -- the Settings app's "Window gap" (-1 or missing: never moved, WINDOW_GAP above stays)
    local gap = shell_state("appearance.json", "windowGap", -1)
    if gap >= 0 then
        WINDOW_GAP = math.floor(gap + 0.5)
    end
end

-- The focus and the pointer: the Settings app's Devices page, Mouse ("Focus on cursor", "Cursor
-- follows focus"), kept in ~/.local/state/frameshell/system.json. The shell hands a change to
-- Hyprland right away (modules/HyprSync.qml); this is what Hyprland starts with.
local FOCUS_FOLLOWS_MOUSE  = shell_state("system.json", "focusFollowsMouse", false)
local CURSOR_FOLLOWS_FOCUS = shell_state("system.json", "cursorFollowsFocus", true)

-- Blur: the Settings app's Blur page, kept in ~/.local/state/frameshell/blur.json (the shell
-- hands a change to Hyprland right away). "Apply blur to windows" blurs what is behind
-- see-through windows (it makes no window see-through: that is the app's own setting, e.g.
-- kitty's background_opacity). The shell itself is never see-through.
local WINDOW_BLUR     = shell_state("blur.json", "windowBlur", true)
local BLUR_SIZE       = shell_state("blur.json", "blurSize", 7)
local BLUR_PASSES     = shell_state("blur.json", "blurPasses", 2)
local BLUR_BRIGHTNESS = shell_state("blur.json", "blurBrightness", 1.0)
local BLUR_CONTRAST   = shell_state("blur.json", "blurContrast", 0.9)
-- "Bubble mode" there (also with "Apply blur to windows" off): these instead, and Hyprland's "acrylic" blur (below, after hl.config;
-- the shell has the same values: bubbleBlur in Config.qml, bubbleConf in modules/HyprSync.qml)
local BUBBLE_MODE     = shell_state("blur.json", "bubbleMode", false)
if BUBBLE_MODE then
    WINDOW_BLUR = true
    BLUR_SIZE, BLUR_PASSES, BLUR_BRIGHTNESS, BLUR_CONTRAST = 2, 1, 1, 1
end
local WINDOW_ROUNDING = shell_setting("cornerRadius", 30)
do      -- the Settings app's "Corner rounding" (-1 or missing: never moved, cornerRadius stays)
    local r = shell_state("appearance.json", "cornerRounding", -1)
    if r >= 0 then
        WINDOW_ROUNDING = math.floor(r + 0.5)
    end
end
local SHADOWS         = shell_setting("shadows", true, "bool")
local SHADOW_STRENGTH = shell_setting("shadowStrength", 0.6, "real")

-- The shadow under every window: soft and even on all sides. The darkness is shadowStrength x
-- these factors (0.6 x 0.6 = 36 %), for the focused window and the others. HyprSync.qml reads
-- the two factors from this file, so change them only here.
-- Keep SHADOW_RANGE close to WINDOW_GAP: the strip of wallpaper between the windows and the
-- notch / frame is only WINDOW_GAP wide, and a much longer shadow darkens it unevenly.
local SHADOW_RANGE    = 20                -- how far it reaches, in screen pixels
local SHADOW_OFFSET   = 0                 -- how much lower than the window
local SHADOW_ACTIVE   = 0.6
local SHADOW_INACTIVE = 0.6

-- "rgba(000000XX)": black with the given opacity (0 ... 1)
local function shadow_color(alpha)
    alpha = math.max(0, math.min(1, alpha))
    return string.format("rgba(000000%02x)", math.floor(alpha * 255 + 0.5))
end


--------------------
---- MONITOR    ----
--------------------

-- One monitor, everything automatic, at its highest refresh rate ("highrr"; "preferred" =
-- the mode the screen suggests, "highres" = its highest resolution). To fix a mode / scale,
-- e.g. for a 4K screen:
--   hl.monitor({ output = "DP-1", mode = "3840x2160@144", position = "0x0", scale = 1.5 })
-- (find the output name with `hyprctl monitors`). The shell scales itself to the screen.
hl.monitor({
    output   = "",
    mode     = "highrr",
    position = "auto",
    scale    = "auto",
})


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- Cursor (see CURSOR_THEME in SETTINGS). Apps read these too - and so does Hyprland itself:
-- it picks its first cursor right after reading this file, so the cursor is Simp1e from the
-- very first moment after you log in.
hl.env("XCURSOR_THEME",   CURSOR_THEME)
hl.env("XCURSOR_SIZE",    tostring(CURSOR_SIZE))
hl.env("HYPRCURSOR_SIZE", tostring(CURSOR_SIZE))
-- Simp1e is an XCursor theme. With hyprcursor on, Hyprland would start with some other
-- (hyprcursor) theme that is installed - a white cursor for about a second, until the
-- "hyprctl setcursor" below. Off: always the XCursor theme above.
hl.config({ cursor = {
    enable_hyprcursor = false,
    no_warps          = not CURSOR_FOLLOWS_FOCUS,  -- false: focusing a window with the keys moves the pointer to it
} })

-- NVIDIA --------------------------------------------------------------------
-- Only on a computer with an NVIDIA card (has_nvidia_gpu below): on AMD / Intel graphics these
-- would break video decoding and OpenGL in X11 apps.
-- Left out on purpose: GBM_BACKEND=nvidia-drm (it crashes Firefox / some Electron apps on
-- several driver versions). With a second (integrated) GPU, pin the one Hyprland should use:
--   hl.env("AQ_DRM_DEVICES", "/dev/dri/card1:/dev/dri/card0")
-- The mouse cursor: NVIDIA's hardware cursor often keeps the default arrow (or flickers /
-- vanishes) under Hyprland, so on an NVIDIA card Hyprland draws the cursor itself. Other
-- GPUs keep the hardware cursor. Force it either way: 0 = hardware, 1 = drawn by Hyprland.
local function has_nvidia_gpu()
    for i = 0, 15 do
        local f = io.open("/sys/class/drm/card" .. i .. "/device/vendor", "r")
        if f then
            local vendor = f:read("l")
            f:close()
            if vendor and vendor:lower() == "0x10de" then
                return true
            end
        end
    end
    return false
end
if has_nvidia_gpu() then
    hl.env("LIBVA_DRIVER_NAME",         "nvidia")   -- video decoding through nvidia-vaapi-driver
    hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
    hl.env("NVD_BACKEND",               "direct")   -- nvidia-vaapi-driver backend
    hl.config({ cursor = { no_hardware_cursors = 1 } })
end

-- Toolkits (Qt, GTK, Electron, Firefox run natively on Wayland) -------------------
hl.env("QT_QPA_PLATFORM",                     "wayland;xcb")
-- qt5ct: Qt 5 apps read ~/.config/qt5ct, Qt 6 apps ~/.config/qt6ct (qt6ct answers to this name too)
hl.env("QT_QPA_PLATFORMTHEME",                "qt5ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("GDK_BACKEND",                         "wayland,x11,*")
hl.env("SDL_VIDEODRIVER",                     "wayland,x11")
hl.env("ELECTRON_OZONE_PLATFORM_HINT",        "auto")
hl.env("MOZ_ENABLE_WAYLAND",                  "1")


-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
    -- the cursor: Hyprland's own (Simp1e is an XCursor theme, setcursor loads it as such) and
    -- the one GTK apps use
    hl.exec_cmd("hyprctl setcursor " .. CURSOR_THEME .. " " .. CURSOR_SIZE)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme " .. CURSOR_THEME ..
        " && gsettings set org.gnome.desktop.interface cursor-size " .. CURSOR_SIZE)
    -- GTK apps: no pasting with the middle mouse button either (see misc.middle_click_paste)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-enable-primary-paste false")
    -- GTK apps: no minimise / maximise / close buttons in their title bars (Hyprland handles
    -- the windows). gtk-3.0/gtk.css and gtk-4.0/gtk.css hide the ones an app makes anyway.
    hl.exec_cmd("gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:'")

    hl.exec_cmd(qs)                                                -- the whole desktop UI (also the notification daemon)
    -- the password dialog for admin rights is the shell's own (modules/PolkitAuth.qml); it starts
    -- hyprpolkitagent by itself if it cannot do the job
    hl.exec_cmd(lockscreen .. " --resident")                       -- the lock screen waits in the background, so locking is instant
    hl.exec_cmd("hypridle")                                        -- locks before suspend; no idle lock / screen off (hypridle.conf)
    hl.exec_cmd("wl-clip-persist --clipboard regular")             -- what you copy stays copied after the app closes
    hl.exec_cmd("wl-paste --type text  --watch cliphist store")    -- clipboard history (the panel on the left edge)
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- Dark mode, the Frame GTK theme (the shell's colours) + icon pack for GTK apps. Done once per install
    -- (install.sh removes the marker file, so a re-install applies it again).
    hl.exec_cmd([[[ -e ~/.local/state/frameshell/gsettings ] || { gsettings set org.gnome.desktop.interface color-scheme prefer-dark && gsettings set org.gnome.desktop.interface gtk-theme Frame && gsettings set org.gnome.desktop.interface icon-theme YAMIS && mkdir -p ~/.local/state/frameshell && touch ~/.local/state/frameshell/gsettings; }]])
end)


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- The shell reserves the frame, its border, the bottom bar and the notch as screen space, so
-- windows never go under them. WINDOW_GAP is added on top of that: the strip of wallpaper you
-- see between the frame and a window, and between two windows.
--
-- gaps_in belongs to one window: each window is pulled in by gaps_in on every side that touches
-- another window, so the space between two neighbours is the "right" half of the left window
-- plus the "left" half of the right one (likewise bottom + top). We split WINDOW_GAP in two
-- whole numbers (7 + 8 = 15), because Hyprland only takes integers and 2 x 7 would be 14.
-- float_gaps does the same for floating windows (and for them in "fullscreen").
local function gap_config(gap)
    local lo = gap // 2
    local hi = gap - lo
    return { gaps_in = { top = lo, left = lo, right = hi, bottom = hi }, gaps_out = gap, float_gaps = gap }
end
local GAPS = gap_config(WINDOW_GAP)

-- The window border colours: windowBorderActive (the focused window) and windowBorderInactive (the others) of
-- the shell's colour theme in use - each theme in Config.qml (`themes`) has its own. Hyprland
-- starts with the ones of the theme you picked (~/.local/state/frameshell/theme); the theme
-- switcher (SUPER + CTRL + Up / Down) and a save of Config.qml switch them right away (the shell hands
-- them over: modules/HyprSync.qml). A theme that leaves one out gets the first theme's
-- (Default), as in the shell; without Config.qml, the ones below.
local function shell_theme()
    local ok, name = pcall(function()
        local base = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
        local file = io.open(base .. "/frameshell/theme", "r")
        if not file then
            return nil
        end
        local text = file:read("a") or ""
        file:close()
        return text:match("^%s*(.-)%s*$")
    end)
    return ok and name or "Default"
end

-- "#c4c4c4" / "#80c4c4c4" (#AARRGGBB, like Qt) / "#ccc" as Hyprland writes it: "rgba(c4c4c4ff)"
local function hypr_color(hex)
    hex = hex:gsub("^#", "")
    if #hex == 3 then
        hex = hex:gsub("(%x)", "%1%1")
    end
    if #hex == 6 then
        return "rgba(" .. hex:lower() .. "ff)"
    elseif #hex == 8 then
        return "rgba(" .. hex:sub(3):lower() .. hex:sub(1, 2):lower() .. ")"
    end
    return nil
end

-- a colour of the theme `name` in Config.qml, as Hyprland writes it (nil: not found)
local function theme_color(name, key)
    local ok, value = pcall(function()
        local base = os.getenv("XDG_CONFIG_HOME") or ((os.getenv("HOME") or "") .. "/.config")
        local file = io.open(base .. "/quickshell/frame/Config.qml", "r")
        if not file then
            return nil
        end
        local text = file:read("a") or ""
        file:close()
        local start = text:find("property%s+var%s+themes%s*:%s*%[")
        if not start then
            return nil
        end
        -- the list of themes, without its comments; each theme is one { ... }
        local list = text:sub(start):gsub("//[^\n]*", ""):match("%b[]")
        if not list then
            return nil
        end
        local first, found
        for entry in list:gmatch("%b{}") do
            first = first or entry
            if entry:match('[^%w]name%s*:%s*"([^"]*)"') == name then
                found = entry
                break
            end
        end
        local function get(entry)
            local hex = entry and entry:match("[^%w]" .. key .. '%s*:%s*"(#%x+)"')
            return hex and hypr_color(hex)
        end
        return get(found) or get(first)
    end)
    return ok and value or nil
end

local THEME = shell_theme() or "Default"
if THEME == "Mocha" then
    THEME = "Catppuccin Mocha"      -- the Mocha theme of earlier versions
end
local BORDERS = {
    active_border   = theme_color(THEME, "windowBorderActive") or "rgba(c4c4c4ff)",
    inactive_border = theme_color(THEME, "windowBorderInactive") or "rgba(313131ff)",
}

hl.config({
    general = {
        gaps_in     = GAPS.gaps_in,
        gaps_out    = GAPS.gaps_out,                  -- window <-> frame
        float_gaps  = GAPS.float_gaps,                -- the same for floating windows
        border_size = WINDOW_BORDER,                  -- ring around every window = "Window border" in the Settings app (0 = none)

        col = {                                       -- the colours of the shell's theme: windowBorderActive / windowBorderInactive in Config.qml
            active_border   = BORDERS.active_border,  -- focused window
            inactive_border = BORDERS.inactive_border,
        },

        resize_on_border = true,                      -- drag the gap between tiles to resize
        no_focus_fallback = true,                     -- moving focus past the last window does not wrap around to the
                                                      -- other side (so SUPER + Left / Right can go on to the next workspace)
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding       = WINDOW_ROUNDING,             -- window corners = the Settings app's "Corner rounding" (Appearance;
                                                      -- until it is moved, cornerRadius in Config.qml: 30 = 4K, ~13 = 1080p).
                                                      -- The border sits outside it, so a window's outer corner is
                                                      -- cornerRadius + the border's width, like the frame's corners.
        rounding_power = 2,                           -- 2 = a true circle arc

        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        -- soft shadow under every window (on / off and how dark: shadows / shadowStrength in Config.qml)
        shadow = {
            enabled        = SHADOWS and SHADOW_STRENGTH > 0,
            range          = SHADOW_RANGE,
            render_power   = 3,               -- how fast it fades: 1 = slowly ... 4 = quickly
            offset         = { 0, SHADOW_OFFSET },
            color          = shadow_color(SHADOW_STRENGTH * SHADOW_ACTIVE),
            color_inactive = shadow_color(SHADOW_STRENGTH * SHADOW_INACTIVE),
        },
        -- the Settings app's Blur page (BLUR_* above): on with "Apply blur to windows"
        blur   = {
            enabled    = WINDOW_BLUR,
            size       = BLUR_SIZE,
            passes     = BLUR_PASSES,
            brightness = BLUR_BRIGHTNESS,
            contrast   = BLUR_CONTRAST,
        },
    },

    dwindle = {
        preserve_split = true,
        force_split    = 2,                           -- new windows always open on the right (or below), wherever the mouse is
    },
    master  = { new_status = "master" },

    animations = { enabled = true },

    misc = {
        force_default_wallpaper    = 0,               -- the shell draws the wallpaper
        background_color           = "rgb(000000)",   -- black until then: after logging in the desktop fades in from black
        disable_hyprland_logo      = true,
        disable_splash_rendering   = true,
        focus_on_activate          = true,            -- apps may ask for focus (a link opened from another app)
        mouse_move_enables_dpms    = true,            -- wake the screen after hypridle switched it off
        key_press_enables_dpms     = true,
        allow_session_lock_restore = true,            -- if the lock screen ever crashes, lock.sh starts hyprlock in its place
        middle_click_paste         = false,           -- no pasting with the middle mouse button (scroll wheel click)
    },

    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },
})

-- Bubble mode (the Settings app's Blur page): see-through windows look like glass bubbles.
-- Hyprland's "acrylic" blur, 0.57 or newer - on its own and with pcall, as an older Hyprland does
-- not know it. Size, passes, brightness and contrast: BLUR_* above. The shell sends the same when
-- you switch it (bubbleConf in modules/HyprSync.qml): change both.
if BUBBLE_MODE then
    pcall(hl.config, { decoration = { blur = {
        variant = "acrylic",
        acrylic = {
            aberration = 0.25,
            bulb       = 48.0,
            clarity    = 0.5,
            refraction = 20.0,
            tint       = "0x00FFFFFF",
        },
    } } })
end


-------------------------------
---- EQUAL-SIZED NEW TILES ----
-------------------------------

-- Why a new tile used to come out bigger than the one it split: Hyprland cuts a tile in two equal
-- BOXES, and only then takes the gaps off each box. A tile that touches the edge of the window area
-- has no gap on that side (the gap to the frame is already taken off the window area: gaps_out), a
-- tile in the middle has a gap on both sides. So the tile at the edge ends up half a gap bigger
-- (7 or 8 px with a 15 px gap) than its neighbour - and every new tile opens at the edge again.
-- Two tiles hardly show it; with many small tiles the 8 px are easy to see.
--
-- The fix: just before a new tile opens, work out which split ratio makes the two new tiles come out
-- the same size AFTER the gaps, and hand it to dwindle as default_split_ratio (and put it back to 1.0
-- right after, so moving windows around is not touched). It is only ever the split of the tile you
-- are on, the window dwindle cuts in two (dwindle:use_active_for_splits, on by default), so nothing
-- else in the layout moves. Gaps come out the same everywhere, only the sizes change. The pixel
-- rounding that is left is at most 1 px.
--
-- Written for force_split = 2 (the new window is the right / lower half, set in "dwindle" above) and
-- split_width_multiplier = 1 (a tile wider than tall is split left / right). false = off again.
local EQUAL_TILES = true

local split_ratio_now = 1.0

local function set_split_ratio(ratio)
    ratio = math.floor(ratio * 10000 + 0.5) / 10000
    if ratio == split_ratio_now then
        return
    end
    if pcall(hl.config, { dwindle = { default_split_ratio = ratio } }) then
        split_ratio_now = ratio
    end
end

-- where a tile is (its final position, also while it is still animating); nil if it can't tell
local function tile_box(o)
    local ok, at, size = pcall(function() return o.at, o.size end)
    if not ok or type(at) ~= "table" or type(size) ~= "table" then
        return nil
    end
    return { x = at.x, y = at.y, w = size.x, h = size.y }
end

-- The split ratio that makes the tile you are on and the new window (the new one gets the second
-- half) the same size once the gaps are off. 1.0 whenever it can't tell (then dwindle splits in two
-- equal boxes, as it always did).
--
-- A tile is "at the edge" when no other tile of the workspace reaches further out in that direction
-- (the tiles fill the whole window area, so the outermost ones touch its edge).
-- Along the split, the first half (the tile you are on) keeps its own outer gap (`first`: 0 at the
-- edge, else the lower half of the gap) and gets the gap of the split on its far side (`hi`); the
-- second half (the new tile) gets the gap of the split on its near side (`lo`) and the outer gap on
-- its far side (`last`). Same size after the gaps:
--      half_1 - first - hi  =  half_2 - lo - last        ->  ratio = 1 + (first + hi - lo - last) / size
local function equal_split_ratio(w)
    local ws = w.workspace
    local active = hl.get_active_window()
    if w.floating or not ws or not active or active.floating or active.mapped ~= true
        or (active.fullscreen or 0) ~= 0 or active.address == w.address
        or not active.workspace or active.workspace.id ~= ws.id then
        return 1.0
    end

    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    local box
    for _, o in ipairs(hl.get_workspace_windows(ws.id) or {}) do
        if o.address ~= w.address and not o.floating and o.mapped == true and o.hidden ~= true then
            if (o.fullscreen or 0) ~= 0 then
                return 1.0                  -- a maximized / fullscreen window: the tiles' sizes are not up to date
            end
            local b = tile_box(o)
            if b then
                x0, y0 = math.min(x0, b.x), math.min(y0, b.y)
                x1, y1 = math.max(x1, b.x + b.w), math.max(y1, b.y + b.h)
                if o.address == active.address then
                    box = b
                end
            end
        end
    end
    if not box then
        return 1.0
    end

    local lo = WINDOW_GAP // 2             -- the same halves as gap_config() above: left / top ...
    local hi = WINDOW_GAP - lo             -- ... and right / bottom
    local off_left   = (box.x - x0 <= 1) and 0 or lo
    local off_right  = (x1 - (box.x + box.w) <= 1) and 0 or hi
    local off_top    = (box.y - y0 <= 1) and 0 or lo
    local off_bottom = (y1 - (box.y + box.h) <= 1) and 0 or hi

    -- the tile's box, as dwindle sees it (the tile plus the gaps taken off it)
    local box_w = box.w + off_left + off_right
    local box_h = box.h + off_top + off_bottom
    local size, first, last
    if box_w > box_h then
        size, first, last = box_w, off_left, off_right      -- split left / right
    else
        size, first, last = box_h, off_top, off_bottom      -- split top / bottom
    end
    if size <= 0 then
        return 1.0
    end
    return math.max(0.1, math.min(1.9, 1 + (first + hi - lo - last) / size))
end

-- before the new window is put into the layout ...
hl.on("window.open_early", function(w)
    if not EQUAL_TILES then
        return
    end
    local ok, ratio = pcall(equal_split_ratio, w)
    pcall(set_split_ratio, (ok and type(ratio) == "number") and ratio or 1.0)
end)
-- ... and back to normal once it is in (a window that closed on the way: the next one starts again)
hl.on("window.open",  function() pcall(set_split_ratio, 1.0) end)
hl.on("window.close", function() pcall(set_split_ratio, 1.0) end)


-----------------------
---- ANIMATIONS    ----
-----------------------

-- The same motion curves the Caelestia shell uses (Material 3 "emphasized" and "standard").
-- Speeds are in units of 100 ms: speed 4 = 400 ms.
hl.curve("emphasizedDecel", { type = "bezier", points = { {0.05, 0.7}, {0.1, 1}   } })  -- things arriving
hl.curve("emphasizedAccel", { type = "bezier", points = { {0.3,  0},   {0.8, 0.15} } })  -- things leaving
hl.curve("standard",        { type = "bezier", points = { {0.2,  0},   {0,   1}   } })  -- everything else

hl.animation({ leaf = "global",           enabled = true, speed = 10, bezier = "standard" })

-- Windows moving and workspaces sliding share one speed and curve: a window moved to another
-- workspace glides to its new place during the slide and must arrive with it (see the
-- "Moving a window to another workspace" part of the keybindings).
local SLIDE_SPEED = 3                  -- 300 ms
local MOVE_CURVE  = "standard"         -- windows moving (a minimized window coming back borrows "emphasizedDecel" for a moment)

-- windows opening / closing / moving (moving also drives the tile <-> fullscreen change)
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 3,  bezier = "emphasizedDecel", style = "popin 88%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2,  bezier = "emphasizedAccel", style = "popin 88%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = SLIDE_SPEED, bezier = MOVE_CURVE })

-- fades and borders
hl.animation({ leaf = "fade",             enabled = true, speed = 2,  bezier = "standard" })
hl.animation({ leaf = "border",           enabled = true, speed = 3,  bezier = "standard" })

-- workspaces: they slide in from the side, without fading ("slidefade 20%" = short slide + fade,
-- enabled = false = instant)
hl.animation({ leaf = "workspaces",       enabled = true, speed = SLIDE_SPEED, bezier = "standard", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3,  bezier = "emphasizedDecel", style = "slidefadevert 20%" })

-- layer surfaces of other programs (the shell animates its own layers, see the rules below)
hl.animation({ leaf = "layersIn",         enabled = true, speed = 3,  bezier = "emphasizedDecel", style = "slide" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 2,  bezier = "emphasizedAccel", style = "slide" })
hl.animation({ leaf = "fadeLayersIn",     enabled = true, speed = 2,  bezier = "standard" })
hl.animation({ leaf = "fadeLayersOut",    enabled = true, speed = 2,  bezier = "standard" })


---------------
---- INPUT ----
---------------

-- The keyboard, the mouse and the touchpad: the Settings app's Devices page, kept in
-- ~/.local/state/frameshell/input.json (the shell hands a change to Hyprland right away,
-- modules/HyprSync.qml). The last value of each line is what Hyprland uses until you set it
-- there - and what the Settings app shows until then (it reads these lines).
local REPEAT_DELAY      = shell_state("input.json", "repeatDelay", 300)         -- a held key repeats after … ms
local REPEAT_RATE       = shell_state("input.json", "repeatRate", 35)          -- … this many times a second
local NUMLOCK           = shell_state("input.json", "numlock", true)
local MOUSE_SPEED       = shell_state("input.json", "mouseSpeed", -0.75)        -- -1.0 … 1.0, 0 = unchanged, below 0 = slower
local MOUSE_ACCEL       = shell_state("input.json", "mouseAcceleration", true)  -- true = "adaptive" (acceleration), false = "flat" (none)
local MOUSE_SCROLL      = shell_state("input.json", "mouseScrollSpeed", 1.0)    -- 0 … 2
local MOUSE_NATURAL     = shell_state("input.json", "mouseNaturalScroll", false)
local TOUCHPAD_TAP      = shell_state("input.json", "touchpadTap", true)
local TOUCHPAD_NATURAL  = shell_state("input.json", "touchpadNaturalScroll", false)
local TOUCHPAD_TYPING   = shell_state("input.json", "touchpadTyping", true)     -- off while you type
local TOUCHPAD_SCROLL   = shell_state("input.json", "touchpadScrollSpeed", 1.0) -- 0 … 2

hl.config({
    input = {
        kb_layout  = "us",
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",

        numlock_by_default = NUMLOCK,
        repeat_rate        = REPEAT_RATE,
        repeat_delay       = REPEAT_DELAY,

        -- "Focus on cursor" in the Settings app (Devices, Mouse): off = focus changes only when you click
        -- a window, not when the pointer passes over it (2: the window under the pointer still
        -- gets scrolling and hover effects); on = the window under the pointer gets the focus (1)
        follow_mouse                = FOCUS_FOLLOWS_MOUSE and 1 or 2,
        float_switch_override_focus = 0,   -- toggling tiling / floating does not move focus to the pointer either

        -- the mouse (above: MOUSE_…)
        accel_profile  = MOUSE_ACCEL and "adaptive" or "flat",
        sensitivity    = MOUSE_SPEED,
        scroll_factor  = MOUSE_SCROLL,
        natural_scroll = MOUSE_NATURAL,

        -- a touchpad (above: TOUCHPAD_…)
        touchpad = {
            tap_to_click         = TOUCHPAD_TAP,
            natural_scroll       = TOUCHPAD_NATURAL,
            disable_while_typing = TOUCHPAD_TYPING,
            scroll_factor        = TOUCHPAD_SCROLL,
        },
    },
})


---------------------------------
---- FULLSCREEN AND MAXIMIZE ----
---------------------------------

-- Hyprland keeps two fullscreen states per window:
--   internal = what Hyprland does with the window
--   client   = what the app is told
-- with the numbers 0 = normal (a tile), 1 = maximized (fills the window area and keeps the gap,
-- the border and the rounded corners), 2 = fullscreen (covers the whole screen) and, in Hyprland
-- 0.55, 3 = fullscreen that goes back to maximized when it ends (newer versions show it as 2
-- and remember the maximize themselves).
--
-- SUPER + F maximizes (1). F11 goes fullscreen (2) and back; a maximized window comes back
-- maximized. Both states are given to Hyprland and the app alike ("sync_fullscreen"), so when an
-- app asks for fullscreen itself (the button of a video player, a game) or leaves it (Esc in a
-- video), Hyprland follows it.
--
-- FULLSCREEN_LIKE_TILE = true instead keeps fullscreen at internal 1 (inside the frame) and only
-- tells the app 2, so videos and browsers still hide their own controls.

local function set_fullscreen_state(w, internal, client)
    hl.dispatch(hl.dsp.window.fullscreen_state({ window = w, action = "set", internal = internal, client = client }))
end

-- Re-enables "sync_fullscreen". Hyprland switches it off whenever internal and client differ;
-- with it on again, an app that leaves fullscreen by itself (F11, a video player) also puts
-- the window back into its tile.
local function resync_fullscreen(w)
    hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = "sync_fullscreen", value = "1" }))
end

-- true while the window covers the whole screen (internal state 2 or 3). Safe to call on a
-- window that has just been closed.
local function is_real_fullscreen(w)
    local ok, state = pcall(function() return w.fullscreen end)
    return ok and type(state) == "number" and state >= 2
end

-- Which windows were maximized when they went fullscreen, so F11 can put them back
-- maximized (by window address; Hyprland 0.56+ does not show this in the state itself).
local fs_seen     = {}      -- [address] = the last fullscreen state seen (0, 1, 2 or 3)
local fs_from_max = {}      -- [address] = true while a window that was maximized is fullscreen
local blur_hold   = {}      -- [address] = a number while it keeps the real blur after maximize (below)

local function track_fullscreen(w)
    local ok, id, state = pcall(function() return w.address, w.fullscreen end)
    if not ok or type(id) ~= "string" or type(state) ~= "number" then
        return
    end
    if state < 2 then
        fs_from_max[id] = nil           -- out of fullscreen (F11, the app itself, SUPER + F)
    elseif fs_seen[id] == 1 then
        fs_from_max[id] = true          -- maximized -> fullscreen (F11 or the app)
    elseif fs_seen[id] == 0 then
        fs_from_max[id] = nil           -- tile -> fullscreen
    end
    fs_seen[id] = state
end

local function forget_window(w)
    pcall(function()
        local id = w.address
        fs_seen[id] = nil
        fs_from_max[id] = nil
        blur_hold[id] = nil
    end)
end

-- Turns a window that went into real fullscreen into the framed look (FULLSCREEN_LIKE_TILE).
local function fullscreen_to_tile(w)
    if not is_real_fullscreen(w) then
        return
    end
    local client = w.fullscreen_client
    if type(client) ~= "number" or client < 1 then
        client = 2
    end
    set_fullscreen_state(w, 1, client)
    resync_fullscreen(w)
end

-- The other windows under a maximized or fullscreen one. Hyprland stops drawing the other
-- windows of a workspace while one of its windows is maximized (SUPER + F) or fullscreen (F11,
-- a video, a game): they would be covered anyway - but not through a see-through window (a
-- terminal with background_opacity), which then shows only the wallpaper. So they are kept:
-- marked "over fullscreen", as Hyprland marks a window opened on top of a fullscreen one, they
-- are drawn again - still under it (Hyprland draws them first and the maximized / fullscreen
-- window over them), and the pointer and the keys still go to that one. Floating windows are
-- left alone: marked, they would come up over it (as when you focus one) - on a workspace
-- without tiling, where every window floats, SUPER + F maximizes another way for that ("Maximize
-- on a workspace without tiling" below). Hyprland clears the
-- marks at every change of a fullscreen state (in 0.55 after telling this config), so this runs
-- a moment later. With blur, the window must also blur them instead of only the wallpaper (the
-- rule "frame-blur-under-fullscreen" below).
local under_pending = {}            -- [workspace id] = true while a pass is queued

-- the mark: "allowed_over_fullscreen" since Hyprland 0.56, "over_fullscreen" in 0.55
local function marked_over_fullscreen(o)
    local v = o.allowed_over_fullscreen
    if v == nil then
        v = o.over_fullscreen
    end
    return v == true
end

local function keep_windows_under(ws_id)
    local list = hl.get_workspace_windows(ws_id) or {}
    local covered = false
    for _, o in ipairs(list) do
        local ok, state = pcall(function() return o.fullscreen end)
        if ok and type(state) == "number" and state > 0 then
            covered = true
            break
        end
    end
    if not covered then
        return
    end
    for _, o in ipairs(list) do
        pcall(function()
            if o.fullscreen == 0 and not o.floating and not o.hidden and not marked_over_fullscreen(o) then
                hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = o }))
            end
        end)
    end
end

local function windows_under_later(ws)
    local ok, id = pcall(function() return ws.id end)
    if not ok or type(id) ~= "number" or under_pending[id] then
        return
    end
    under_pending[id] = true
    local queued = pcall(hl.timer, function()
        under_pending[id] = nil
        pcall(keep_windows_under, id)
    end, { timeout = 1, type = "oneshot" })
    if not queued then
        under_pending[id] = nil
    end
end

-- A window that stops being maximized or fullscreen still blurs what is really under it while
-- it shrinks back into its tile (the rule "frame-blur-under-fullscreen" below only lasts as
-- long as it is maximized), so the windows under it do not vanish from its blur at once.
-- (A window that has closed reads as nil; naming it in a dispatch shows an error, so it is
-- checked first: a window that closes while maximized gets nothing.)
local function hold_real_blur(w)
    local ok, id, state, mapped = pcall(function() return w.address, w.fullscreen, w.mapped end)
    if not ok or type(id) ~= "string" or state ~= 0 or mapped ~= true then
        return
    end
    local token = (blur_hold[id] or 0) + 1
    blur_hold[id] = token
    hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = "xray", value = "0" }))
    hl.timer(function()
        if blur_hold[id] ~= token then
            return                      -- maximized and back again since: that one ends it
        end
        blur_hold[id] = nil
        pcall(function()
            if w.mapped == true then    -- not closed in the meantime
                hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = "xray", value = "unset" }))
            end
        end)
    end, { timeout = SLIDE_SPEED * 100 + 150, type = "oneshot" })
end

-- Moving tiled windows (SUPER + SHIFT + arrow keys, SUPER + Z), and a
-- window opening between them (the others make room): while they slide over each other, a
-- see-through one shows the windows it passes, blurred - for that moment they blur what is
-- really under them (the rule "frame-blur-moving" below; behind a tiled window Hyprland
-- normally blurs only a stored copy of the wallpaper). It is a tag, "frame-moving", on the
-- tiled windows of the workspace (`ws_id`, else the one you are on): a tag only changes their
-- rules, the windows are not laid out anew. (A window that has closed reads as nil: skipped.)
local moving_tagged = {}               -- address -> window, tagged right now
local moving_count = 0

local function blur_live_while_moving(ws_id)
    if not ws_id then
        local ws = hl.get_active_workspace()
        if not ws then
            return
        end
        ws_id = ws.id
    end
    for _, o in ipairs(hl.get_workspace_windows(ws_id) or {}) do
        pcall(function()
            local id = o.address
            if not o.floating and type(id) == "string" and not moving_tagged[id] then
                hl.dispatch(hl.dsp.window.tag({ window = o, tag = "+frame-moving" }))
                moving_tagged[id] = o
            end
        end)
    end
    moving_count = moving_count + 1
    local n = moving_count
    pcall(hl.timer, function()
        if n ~= moving_count then
            return                      -- moved again since: that one ends it
        end
        local tagged = moving_tagged
        moving_tagged = {}
        for _, o in pairs(tagged) do
            pcall(function()
                if o.mapped == true then
                    hl.dispatch(hl.dsp.window.tag({ window = o, tag = "-frame-moving" }))
                end
            end)
        end
    end, { timeout = SLIDE_SPEED * 100 + 150, type = "oneshot" })
end

-- a window opened on, or moved to, a workspace with a maximized or fullscreen window
hl.on("window.open", function(w)
    pcall(function() windows_under_later(w.workspace) end)
    -- a window opened into the tiles of the workspace you are on: while it grows in and the
    -- others make room, see-through ones show it (and each other) going by
    pcall(function()
        local ws = w.workspace
        local here = hl.get_active_workspace()
        if not w.floating and ws and here and ws.id == here.id then
            blur_live_while_moving(ws.id)
        end
    end)
end)
hl.on("window.move_to_workspace", function(w, ws)
    windows_under_later(ws)
end)

-- Every change of a window's fullscreen state: F11, SUPER + F, and apps going fullscreen on
-- their own (the fullscreen button of a video player, games). Wrapped in pcall so a hiccup can
-- never break the config.
hl.on("window.fullscreen", function(w)
    track_fullscreen(w)
    pcall(function() windows_under_later(w.workspace) end)
    pcall(hold_real_blur, w)
    if not FULLSCREEN_LIKE_TILE or not is_real_fullscreen(w) then
        return                          -- framed look off, or not a window that covers the screen
    end
    pcall(fullscreen_to_tile, w)
    if is_real_fullscreen(w) then
        -- the change did not stick (Hyprland was still busy): try once more shortly
        hl.timer(function()
            pcall(fullscreen_to_tile, w)
        end, { timeout = 60, type = "oneshot" })
    end
end)

hl.on("window.open_early", forget_window)   -- a new window (addresses are reused)
hl.on("window.close", forget_window)

-- SUPER + F: maximize (fills the window area, keeps the gap and the rounded corners) and back
-- to the tile. A fullscreen window becomes maximized.
local function toggle_maximize()
    local w = hl.get_active_window()
    if not w then
        return
    end
    local state = w.fullscreen
    if type(state) ~= "number" then
        return
    end

    if FULLSCREEN_LIKE_TILE then
        -- the framed look: the app is not told it is maximized
        set_fullscreen_state(w, state ~= 0 and 0 or 1, 0)
    elseif state == 1 then
        set_fullscreen_state(w, 0, 0)               -- maximized -> its tile
    else
        set_fullscreen_state(w, 1, 1)               -- tile or fullscreen -> maximized
    end
end

-- F11: fullscreen on / off.
local function toggle_fullscreen()
    local w = hl.get_active_window()
    if not w then
        return
    end
    local state = w.fullscreen
    if type(state) ~= "number" then
        return
    end

    if FULLSCREEN_LIKE_TILE then
        -- the framed look: fill the window area, tell the app it is fullscreen
        if state ~= 0 then
            set_fullscreen_state(w, 0, 0)
        else
            set_fullscreen_state(w, 1, 2)
            resync_fullscreen(w)
        end
        return
    end

    local id = w.address                            -- nil only if the window just closed
    if state >= 2 then
        -- leave fullscreen: back to maximized if it was maximized before, else to its tile
        local back_to_max = state == 3 or (id ~= nil and fs_from_max[id] == true)
        if id ~= nil then
            fs_from_max[id] = nil
        end
        if back_to_max then
            set_fullscreen_state(w, 1, 1)
        else
            hl.dispatch(hl.dsp.window.fullscreen({ window = w, mode = "fullscreen", action = "unset" }))
        end
    else
        -- cover the screen; from maximized it is 3 ("maximized + fullscreen", see above), so
        -- leaving it - with F11 or in the app - goes back to maximized
        if id ~= nil then
            fs_seen[id] = state
            fs_from_max[id] = (state == 1) or nil
        end
        local target = state == 1 and 3 or 2
        set_fullscreen_state(w, target, target)
    end
end


---------------------
---- KEYBINDINGS ----
---------------------

-- Hyprland's default keybinds (the ones in Hyprland's own example config), then the shell's
-- extras on keys the defaults leave free. Every bind has a `description`: the Settings app's
-- Keybinds page lists them from there (hyprctl binds -j), also ones you add yourself.
--
-- The one key that takes a combination away from apps: F11 (fullscreen).

local mod = "SUPER"

-- The app launcher (SUPER + R), the app switcher (SUPER + Space), the emoji picker (SUPER + .) and
-- the AI chat (SUPER + A) close when you use any other shortcut ----------------------------
-- The shell tells Hyprland when they open and close (modules/Launcher.qml, Switcher.qml,
-- EmojiPicker.qml and services/Ai.qml call hyprctl dispatch 'frameshell_launcher(true / false)' /
-- 'frameshell_switcher(true / false)' / 'frameshell_emoji(true / false)' / 'frameshell_ai(true / false)'),
-- and while one is open every key bind below closes it first, then does what it does.
-- (Talking, SUPER + Backspace, leaves the AI chat open: what you say goes into it.)
-- Not their own keys (SUPER + R toggles the launcher, SUPER + Space steps the switcher, SUPER + .
-- toggles the emoji picker), not
-- letting go of SUPER (that ends SUPER + Space, and comes right after SUPER + R) and not the
-- mouse binds: those are off while one is open (mouse_binds below), so a click with SUPER held
-- reaches them too - and closes them, like any click outside them - instead of dragging a window.
-- The shortcut waits until the launcher / switcher has let go of the keyboard: while it holds
-- it (exclusively), Hyprland keeps the focus on it and ignores focusing a window, so SUPER + Left
-- / Right would go to the wrong window or not on to the next workspace. The shell says when it
-- has closed; LAUNCHER_SETTLE ms later the shortcut runs. Should the shell not answer, it
-- runs after LAUNCHER_WAIT ms anyway.
local LAUNCHER_SETTLE = 60
local LAUNCHER_WAIT   = 600
local launcher_open = false
local switcher_open = false
local emoji_open    = false
-- (these two are globals: this file is near Lua's limit of 200 local names)
frameshell_ai_open = false                                      -- the AI chat has the keyboard
frameshell_ai_key  = hl.dsp.event("frameshell-ai toggle")       -- SUPER + A (the shell's services/Ai.qml)
local launcher_toggle = hl.dsp.exec_cmd(launcher)      -- SUPER + R (bound below)
local waiting = {}            -- shortcuts used while the launcher / switcher was closing, in order
local closing = 0             -- counts the closes (a late fallback of an earlier one does nothing)
-- shortcuts that don't wait (they close the launcher and run at once): SUPER + Space - the
-- switcher takes the keyboard itself, and waiting, a quick tap would let go of SUPER before it is there
local launcher_immediate = {}
-- the switcher's own shortcuts (SUPER + Space): they step it, they don't close it
local switcher_keys = {}

-- what a bind does: a dispatcher or a function
local function run(action)
    if type(action) == "function" then
        action()
    else
        hl.dispatch(action)
    end
end

local function run_waiting()
    local list = waiting
    waiting = {}
    for _, action in ipairs(list) do
        pcall(run, action)
    end
end

-- SUPER + left / right drag (moving / resizing windows, bound below): off while the launcher,
-- the switcher or the emoji picker is open
local mouse_binds = {}
local function update_mouse_binds()
    local on = not launcher_open and not switcher_open and not emoji_open and not frameshell_ai_open
    for _, b in ipairs(mouse_binds) do
        pcall(function() b:set_enabled(on) end)
    end
end

-- all closed: what was waiting runs
local function closed_now()
    update_mouse_binds()
    if not launcher_open and not switcher_open and not emoji_open and not frameshell_ai_open and #waiting > 0 then
        hl.timer(run_waiting, { timeout = LAUNCHER_SETTLE, type = "oneshot" })
    end
end

function frameshell_launcher(open)
    return function()
        launcher_open = open == true
        closed_now()
    end
end

function frameshell_switcher(open)
    return function()
        switcher_open = open == true
        closed_now()
    end
end

function frameshell_emoji(open)
    return function()
        emoji_open = open == true
        closed_now()
    end
end

function frameshell_ai(open)
    return function()
        frameshell_ai_open = open == true
        closed_now()
    end
end

-- close the launcher / switcher (the switcher without switching) / emoji picker / AI chat, then do `action`
local function close_then(action)
    waiting[#waiting + 1] = action
    if #waiting > 1 then
        return                -- already closing: it runs after the ones before it
    end
    closing = closing + 1
    local n = closing
    if launcher_open then
        hl.exec_cmd(qs .. " ipc call launcher close")
    end
    if switcher_open then
        hl.exec_cmd(qs .. " ipc call switcher cancel")
    end
    if emoji_open then
        hl.dispatch(hl.dsp.event("frameshell-emoji close"))
    end
    if frameshell_ai_open then
        hl.dispatch(hl.dsp.event("frameshell-ai close"))
    end
    hl.timer(function()
        if closing == n and #waiting > 0 then
            launcher_open = false
            switcher_open = false
            emoji_open    = false
            frameshell_ai_open = false
            update_mouse_binds()
            run_waiting()
        end
    end, { timeout = LAUNCHER_WAIT, type = "oneshot" })
end

-- hl.bind, closing the launcher / switcher / emoji picker first (hands back what hl.bind does:
-- the number keys of "10 workspaces" switch theirs on and off, frameshell_workspaces below).
-- It also remembers what every key does, for the on-screen keyboard's Super key
-- (frameshell_osk_key below).
local bind
do
    -- "SUPER + ALT + W" (a bind) or "SUPER ALT w" (the on-screen keyboard) -> "SUPER ALT W":
    -- the modifiers in one order, the key in capitals (binds don't mind the case)
    local MODS = { SUPER = "SUPER", MOD4 = "SUPER", WIN = "SUPER", LOGO = "SUPER", META = "SUPER",
                   SHIFT = "SHIFT", CTRL = "CTRL", CONTROL = "CTRL", ALT = "ALT", MOD1 = "ALT" }
    local ORDER = { "SUPER", "SHIFT", "CTRL", "ALT" }
    local function combo(text)
        local parts = {}
        for p in tostring(text):gmatch("[^%s+]+") do
            parts[#parts + 1] = p
        end
        local key = table.remove(parts)
        if not key then
            return ""
        end
        local has = {}
        for _, m in ipairs(parts) do
            local name = MODS[m:upper()]
            if name then
                has[name] = true
            end
        end
        local out = {}
        for _, m in ipairs(ORDER) do
            if has[m] then
                out[#out + 1] = m
            end
        end
        out[#out + 1] = key:upper()
        return table.concat(out, " ")
    end

    -- "SUPER W" -> { press = what the key does, release = what letting go of it does }
    local keys = {}
    local function remember(key, phase, action)
        local c = combo(key)
        keys[c] = keys[c] or {}
        keys[c][phase] = action
    end

    bind = function(key, action, opts)
        if opts and opts.mouse then
            return hl.bind(key, action, opts)
        end
        if opts and opts.release then
            remember(key, "release", action)
            return hl.bind(key, action, opts)
        end
        local function pressed()
            if switcher_open and switcher_keys[action] then
                run(action)                      -- the switcher's own key: the next app
            elseif action == launcher_toggle and not switcher_open and not emoji_open and not frameshell_ai_open then
                run(action)                      -- the launcher's own key: open / close it
            elseif action == emoji_toggle and not switcher_open and not launcher_open and not frameshell_ai_open and #waiting == 0 then
                run(action)                      -- the emoji picker's own key: open / close it
            elseif launcher_immediate[action] then
                if launcher_open then
                    launcher_open = false
                    hl.exec_cmd(qs .. " ipc call launcher close")
                end
                if emoji_open then
                    emoji_open = false
                    hl.dispatch(hl.dsp.event("frameshell-emoji close"))
                end
                -- (not for SUPER + Backspace: you talk to the AI chat; SUPER + A closes it itself)
                if frameshell_ai_open and launcher_immediate[action] ~= "ai" then
                    frameshell_ai_open = false
                    hl.dispatch(hl.dsp.event("frameshell-ai close"))
                end
                run(action)
            elseif launcher_open or switcher_open or emoji_open or frameshell_ai_open or #waiting > 0 then
                close_then(action)               -- (still waiting ones: after them)
            else
                run(action)
            end
        end
        remember(key, "press", pressed)
        return hl.bind(key, pressed, opts)
    end

    -- The on-screen keyboard (the shell's services/Osk.qml) with its Super key on: a click on a
    -- key is that SUPER shortcut, as if pressed on the keyboard -
    --   hyprctl dispatch 'frameshell_osk_key("SUPER", "q", "press")'
    -- "press" as the key goes down, "release" as it is let go ("SUPER", "SUPER_L", "release":
    -- Super clicked off, letting go of SUPER - it ends SUPER + Space and lets speech to text
    -- type). A key without a shortcut goes to the focused window, as from the keyboard.
    function frameshell_osk_key(mods, key, phase)
        return function()
            phase = phase or "press"
            local entry = keys[combo((mods or "") .. " " .. (key or ""))]
            local action = entry and entry[phase]
            if action then
                pcall(run, action)
            elseif phase == "press" and key and key ~= "" then
                hl.dispatch(hl.dsp.send_shortcut({ mods = mods or "", key = key }))
            end
        end
    end
end

-- the same action on several keys
local function bind_keys(keys, action, opts)
    for _, key in ipairs(keys) do
        bind(key, action, opts)
    end
end

-- Toggle window tiling (per workspace): switched off, every window on the current
-- workspace floats - the size of one tile of four (a 2 x 2 grid) in the middle of the screen -
-- and new windows opened there float the same way. Switch it on again to tile them. A window moved
-- from a tiled workspace to one without tiling floats the same way, and one moved from a
-- workspace without tiling to a tiled one is tiled (move_to_workspace below). There the window
-- that gets the focus comes to the front (but not over a maximized / F11 one: "Tiling off: the
-- focused window comes to the front" below).
local untiled = {}                     -- workspace id -> true while tiling is off there

-- The shell shows those workspaces' pills a bit lighter (services/Spaces.qml): their numbers go
-- into ~/.local/state/frameshell/untiled, written in one go (a whole new file), whenever they
-- change - and none when Hyprland starts or reloads this file (tiling is on everywhere then).
local UNTILED_FILE = (os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")) .. "/frameshell/untiled"

local function save_untiled()
    pcall(function()
        local ids = {}
        for id in pairs(untiled) do
            ids[#ids + 1] = id
        end
        table.sort(ids)
        local part = UNTILED_FILE .. ".part"
        local f = io.open(part, "w")
        if not f then
            return                      -- no state folder yet: the shell has not run
        end
        f:write(table.concat(ids, " "), "\n")
        f:close()
        if not os.rename(part, UNTILED_FILE) then
            os.remove(part)
        end
    end)
end
save_untiled()

local function set_floating(w, on)
    hl.dispatch(hl.dsp.window.float({ window = w, action = on and "enable" or "disable" }))
end

local function window_id(w)
    if not w then
        return nil
    end
    local ok, address = pcall(function() return w.address end)
    return ok and address or nil
end

-- where a window is (its final position, also while it is still animating)
local function box_of(w)
    local ok, at, size = pcall(function() return w.at, w.size end)
    if not ok or type(at) ~= "table" or type(size) ~= "table" then
        return nil
    end
    return { x = at.x, y = at.y, w = size.x, h = size.y }
end

-- the size of the screen of monitor `m` in layout pixels (errors if `m` is no monitor)
local function screen_size(m)
    local scale = (type(m.scale) == "number" and m.scale > 0) and m.scale or 1
    local sw, sh = m.width / scale, m.height / scale
    if type(m.transform) == "number" and m.transform % 2 == 1 then
        sw, sh = sh, sw                       -- turned by 90 / 270 degrees
    end
    return sw, sh
end

-- the whole screen of monitor `m` (nil if it can't tell)
local function screen_box(m)
    local ok, b = pcall(function()
        local sw, sh = screen_size(m)
        return { x = m.x, y = m.y, w = math.floor(sw + 0.5), h = math.floor(sh + 0.5) }
    end)
    if ok and b and b.w >= 100 and b.h >= 100 then
        return b
    end
    return nil
end

-- two boxes are the same, give or take 2 px
local function near(a, b)
    return a ~= nil and b ~= nil and math.abs(a.x - b.x) <= 2 and math.abs(a.y - b.y) <= 2
        and math.abs(a.w - b.w) <= 2 and math.abs(a.h - b.h) <= 2
end

-- The window area of monitor `m`: the screen less what the shell reserves (frame, notch,
-- bottom bar) and WINDOW_GAP around it. nil if the monitor can't tell (Hyprland before 0.56:
-- no "reserved").
local function window_area(m)
    local ok, a = pcall(function()
        local r = m.reserved
        if type(r) ~= "table" then
            return nil
        end
        local sw, sh = screen_size(m)
        return {
            x = m.x + (r.left or 0) + WINDOW_GAP,
            y = m.y + (r.top or 0) + WINDOW_GAP,
            w = sw - (r.left or 0) - (r.right or 0) - 2 * WINDOW_GAP,
            h = sh - (r.top or 0) - (r.bottom or 0) - 2 * WINDOW_GAP,
        }
    end)
    return ok and a or nil
end

-- Where a window goes when tiling is off: one tile of four in a 2 x 2 grid (half the window
-- area each way, less the WINDOW_GAP between two tiles), in the middle of the window area of
-- monitor `m`. nil if the monitor can't tell.
local function untiled_box(m)
    local a = window_area(m)
    if not a then
        return nil
    end
    local w = math.floor((a.w - WINDOW_GAP) / 2)
    local h = math.floor((a.h - WINDOW_GAP) / 2)
    if w < 100 or h < 100 then
        return nil
    end
    return { x = math.floor(a.x + (a.w - w) / 2), y = math.floor(a.y + (a.h - h) / 2), w = w, h = h }
end

-- float `w` on box `b` (resize first: it resizes around its centre)
local function float_on(w, b)
    set_floating(w, true)
    if b then
        hl.dispatch(hl.dsp.window.resize({ window = w, x = b.w, y = b.h }))
        hl.dispatch(hl.dsp.window.move({ window = w, x = b.x, y = b.y }))
    end
end

-- Maximize on a workspace without tiling ----------------------------------------------
-- Hyprland draws the other windows under a maximized one only if they are tiled ("the other
-- windows under a maximized or fullscreen one" above); a floating window it can only draw over
-- it, never under it. On a workspace without tiling every window floats, so a see-through
-- maximized window there would show only the wallpaper. So there SUPER + F maximizes a window
-- as a floating window: it gets the size and the place of a maximized one (the window area
-- less the ring around the window: the same gap and rounded corners) and comes to the front;
-- the other windows stay where they are, under it, and show through. SUPER + F again puts it
-- back where it was; dragged or resized with the mouse it is a plain window again (SUPER + F
-- then maximizes it again). Hyprland and the app don't count it as maximized: a window that
-- opens there opens over it. F11 there works the same way ("Fullscreen on a workspace without
-- tiling" below).
local float_max = {}        -- [address] = { x, y, w, h }: where SUPER + F puts it back

-- where a maximized window is on monitor `m` (nil if the monitor can't tell)
local function max_box(m)
    local a = window_area(m)
    if not a then
        return nil
    end
    local ok, v = pcall(hl.get_config, "general.border_size")
    local ring = (ok and type(v) == "number" and v >= 0) and v or WINDOW_BORDER
    local b = {
        x = math.floor(a.x + ring + 0.5), y = math.floor(a.y + ring + 0.5),
        w = math.floor(a.w - 2 * ring + 0.5), h = math.floor(a.h - 2 * ring + 0.5),
    }
    if b.w < 100 or b.h < 100 then
        return nil
    end
    return b
end

-- true while `w` floats maximized like that (by where it is: also after a reload of this file)
local function at_max_box(w)
    local ok, yes = pcall(function()
        return w.floating and w.fullscreen == 0 and near(box_of(w), max_box(w.monitor))
    end)
    return ok and yes == true
end

-- `b` if its middle is in the window area of monitor `m` (else nil: it was on another screen)
local function on_screen(m, b)
    local a = b and window_area(m)
    if not a then
        return nil
    end
    local cx, cy = b.x + b.w / 2, b.y + b.h / 2
    if cx < a.x or cx > a.x + a.w or cy < a.y or cy > a.y + a.h then
        return nil
    end
    return b
end

-- maximize `w` like that; `back` = where SUPER + F puts it back (default: where it is now).
-- false if the monitor can't tell where (then nothing changes).
local function float_maximize(w, back)
    local b = max_box(w.monitor or hl.get_active_monitor())
    local id = window_id(w)
    if not b or not id then
        return false
    end
    float_max[id] = back or box_of(w)
    float_on(w, b)
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w }))
    return true
end

-- SUPER + F again: back where it was - or, not known (or on another screen by now), in the
-- middle like a new window
local function float_unmaximize(w)
    local id = window_id(w)
    local m = w.monitor or hl.get_active_monitor()
    local back = on_screen(m, id and float_max[id])
    if id then
        float_max[id] = nil
    end
    float_on(w, back or untiled_box(m))
end

-- From fullscreen (F11) or Hyprland's own maximize to the maximize above. It goes back (SUPER + F)
-- to where it floated before - if it was maximized like this before, to where it was before that
-- (still remembered) - else to `fallback` or the middle. false if the monitor can't tell (then it
-- stays as it is).
local function float_max_from_fullscreen(w, fallback)
    local m = w.monitor or hl.get_active_monitor()
    local mb = max_box(m)
    if not mb then
        return false
    end
    local was_floating = w.floating
    set_fullscreen_state(w, 0, 0)
    local back
    local b = was_floating and box_of(w)
    if b and at_max_box(w) then
        back = float_max[window_id(w) or ""]
    elseif b and b.w >= 100 and b.h >= 100 and b.w <= mb.w and b.h <= mb.h then
        back = b
    end
    return float_maximize(w, back or fallback or untiled_box(m))
end

-- The Settings app's "Window gap" slider (Appearance): the shell runs this with the new gap
-- (modules/HyprSync.qml), and the tiles - and Hyprland's maximize - move to it at once. A
-- window maximized on a workspace without tiling (floating, above) is fitted to the new window
-- area too; new windows there (the middle box) get it from now on.
function frameshell_gap(px)
    px = tonumber(px)
    if not px then
        return
    end
    px = math.max(0, math.floor(px + 0.5))
    if px == WINDOW_GAP then
        return
    end
    local maxed = {}            -- maximized like that with the old gap
    pcall(function()
        for _, w in ipairs(hl.get_windows() or {}) do
            if w.workspace and untiled[w.workspace.id] and at_max_box(w) then
                maxed[#maxed + 1] = w
            end
        end
    end)
    WINDOW_GAP = px
    hl.config({ general = gap_config(px) })
    for _, w in ipairs(maxed) do
        pcall(function()
            float_on(w, max_box(w.monitor or hl.get_active_monitor()))
        end)
    end
end

-- Fullscreen on a workspace without tiling ---------------------------------------------
-- The same for F11 there: Hyprland's fullscreen would hide every other window too. So there F11
-- makes the window a floating window over the whole screen - no border, square corners, in
-- front - and tells the app it is fullscreen (a browser or a video player hides its own
-- controls); the other windows stay under it and show through. Hyprland hides the shell
-- (frame, notch, bottom bar, notifications) only for its own fullscreen, so the shell is told to
-- hide on that screen meanwhile ("ui cover" below; the app switcher and the launcher still
-- open). F11 again, or the app leaving fullscreen by itself (Esc in a video), puts it back:
-- maximized if it was maximized, else where it was; SUPER + F makes it maximized. (Unlike
-- Hyprland's fullscreen it does not keep the screen on.) Apps that go fullscreen by themselves
-- (a game, the fullscreen button of a video) still get Hyprland's fullscreen, as everywhere -
-- for games it is smoother (nothing else is drawn).
local float_fs = {}         -- [address] = { back = box, max = true / false } while it covers the screen

-- true while `w` covers the screen like that (by where it is: also after a reload of this file)
local function covers_screen(w)
    local ok, yes = pcall(function()
        return w.floating and w.fullscreen == 0 and (w.fullscreen_client or 0) >= 2
            and near(box_of(w), screen_box(w.monitor))
    end)
    return ok and yes == true
end

-- covers_screen, or made to cover it like that here (float_fs) - also should the app no longer be
-- told it is fullscreen: what hides the shell (cover_now)
local function covering(w)
    if covers_screen(w) then
        return true
    end
    local ok, yes = pcall(function()
        return float_fs[w.address] ~= nil and w.floating and w.fullscreen == 0
            and near(box_of(w), screen_box(w.monitor))
    end)
    return ok and yes == true
end

local function in_float_fs(w)
    local id = window_id(w)
    return (id ~= nil and float_fs[id] ~= nil) or covers_screen(w)
end

-- The shell hides its overlay on the screens listed (Ui.coveredScreens, modules/Overlay.qml) - at
-- once, as Hyprland hides it for its own fullscreen: an event on Hyprland's event socket, which
-- the shell listens to anyway (modules/UiIpc.qml), "custom>>frameshell-cover DP-1 HDMI-A-1"
-- (none: "frameshell-cover"). Worked out from the windows (the active workspace of each screen),
-- told only when it changes.
local cover_sent = nil      -- the list last told to the shell
local cover_pending = false
local cover_hold = {}       -- [monitor name] = a number while it stays in the list for a moment (hold_cover)

-- `snap`: a screen that comes into the list hides at once, without the shell's fade
-- ("frameshell-cover-now": for hold_cover below)
local function cover_now(snap)
    local names = {}
    for _, m in ipairs(hl.get_monitors() or {}) do
        pcall(function()
            if cover_hold[m.name] then
                names[#names + 1] = m.name
                return
            end
            local ws = m.active_workspace
            if not ws or not untiled[ws.id] then
                return
            end
            for _, o in ipairs(hl.get_workspace_windows(ws.id) or {}) do
                if o.hidden ~= true and covering(o) then
                    names[#names + 1] = m.name
                    return
                end
            end
        end)
    end
    table.sort(names)
    local list = table.concat(names, " ")
    if list ~= cover_sent then
        cover_sent = list
        hl.dispatch(hl.dsp.event((snap and "frameshell-cover-now " or "frameshell-cover ") .. list))
    end
end

local function cover_later()
    if cover_pending then
        return
    end
    cover_pending = true
    local queued = pcall(hl.timer, function()
        cover_pending = false
        pcall(cover_now)
    end, { timeout = 1, type = "oneshot" })
    if not queued then
        cover_pending = false
    end
end

-- Screen `name` stays in the list for `ms` milliseconds - while a window there goes out of or into
-- Hyprland's own fullscreen, which fades the shell by itself: without this the shell would show
-- for a moment in between. `snap`: it hides at once (going out of Hyprland's fullscreen, the
-- shell must be hidden before Hyprland shows it again). A newer hold of the same screen replaces
-- an older one. false if it can't (no timer: it would never end).
local hold_count = 0
local function hold_cover(name, ms, snap)
    if type(name) ~= "string" then
        return false
    end
    hold_count = hold_count + 1
    local n = hold_count
    local queued = pcall(hl.timer, function()
        if cover_hold[name] == n then
            cover_hold[name] = nil
            pcall(cover_now)
        end
    end, { timeout = ms, type = "oneshot" })
    if not queued then
        return false
    end
    cover_hold[name] = n
    pcall(cover_now, snap)
    return true
end

-- for events that come often (focus, workspace): only while something covers a screen
local function cover_maybe()
    if next(float_fs) ~= nil or (cover_sent ~= nil and cover_sent ~= "") then
        cover_later()
    end
end

-- the shell asks for the list when it starts (a restart while a screen is covered)
function frameshell_cover_sync()
    return function()
        cover_sent = nil
        pcall(cover_now)
    end
end
pcall(hl.timer, function() pcall(cover_now) end, { timeout = 1000, type = "oneshot" })   -- after a reload

-- no border, square corners, no shadow
local function fs_props(w, on)
    local function set(prop, value)
        hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = prop, value = on and value or "unset" }))
    end
    set("border_size", "0")
    set("rounding", "0")
    set("no_shadow", "1")
end

-- Pill corners: a tiled window smaller than PILL_W x PILL_H gets corners of half its smaller side.
-- Polled (there is no "window resized" event), so it follows resizing live.
local PILL_W, PILL_H = 60, 60
local POLL_MS = 40
local applied = {}   -- [address] = rounding we set, nil = we haven't touched the window

local function set_round(w, value)
    hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = "rounding", value = value }))
end

local function update_pills()
    local seen = {}
    for _, w in ipairs(hl.get_windows() or {}) do
        pcall(function()
            local id, s = w.address, w.size
            seen[id] = true
            if w.fullscreen ~= 0 then
                applied[id] = nil                       -- fs_props owns the rounding now; recheck after
                return
            end
            if w.floating or not w.mapped or type(s) ~= "table" then
                if applied[id] then set_round(w, "unset"); applied[id] = nil end
                return
            end
            if s.x < PILL_W or s.y < PILL_H then
                local v = tostring(math.floor(math.min(s.x, s.y) / 2))
                if applied[id] ~= v then              -- only talk to Hyprland when it changed
                    set_round(w, v)
                    applied[id] = v
                end
            elseif applied[id] then
                set_round(w, "unset")
                applied[id] = nil
            end
        end)
    end
    for id in pairs(applied) do                          -- forget closed windows (addresses get reused)
        if not seen[id] then applied[id] = nil end
    end
end

hl.timer(function() pcall(update_pills) end, { timeout = POLL_MS, type = "repeat" })

-- F11 there. false if the monitor can't tell its size (then nothing changes).
local function float_fullscreen(w)
    local m = w.monitor or hl.get_active_monitor()
    local sb, id = screen_box(m), window_id(w)
    if not sb or not id then
        return false
    end
    local rec = { back = box_of(w), max = at_max_box(w) }
    fs_props(w, true)
    float_on(w, sb)
    set_fullscreen_state(w, 0, 2)       -- the app is told it is fullscreen ...
    resync_fullscreen(w)                -- ... and may leave it by itself (Esc in a video)
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w }))
    float_fs[id] = rec                  -- last: the steps above must not read as "it left"
    pcall(cover_now)                    -- the shell hides at once, with the window growing
    return true
end

-- A window in Hyprland's own fullscreen (F11 with tiling on, a video) when tiling goes off covers
-- the screen this way instead, so the windows that were tiles under it stay under it - and show
-- through a see-through one (under Hyprland's fullscreen a floating window can only be hidden or
-- drawn over it). F11 again, or the app leaving fullscreen by itself, puts it on `back` (the
-- middle, like a window opened there) - or, if it was maximized before, maximizes it (SUPER + F
-- then puts it on `back`). The shell must be hidden already (hold_cover): Hyprland shows it again
-- as its fullscreen ends. false if the monitor can't tell (then nothing changes).
local function fullscreen_to_float(w, back)
    local m = w.monitor or hl.get_active_monitor()
    local sb, id = screen_box(m), window_id(w)
    if not sb or not id then
        return false
    end
    local from_max = w.fullscreen == 3 or fs_from_max[id] == true
    -- floating first, then the state: a state set while it is tiled stays with the tiling
    -- (Hyprland 0.56 keeps it there), so once floating the app would no longer be told it is
    -- fullscreen - and the shell, which goes by that (covers_screen), would show over it.
    -- (Hyprland floats a fullscreen window by ending its fullscreen, floating it and starting
    -- it again.)
    set_floating(w, true)
    set_fullscreen_state(w, 0, 2)       -- out of Hyprland's fullscreen; the app is still told it is fullscreen
    fs_props(w, true)
    float_on(w, sb)
    resync_fullscreen(w)                -- ... and may leave it by itself (Esc in a video)
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w }))
    if from_max then
        float_max[id] = back
    end
    float_fs[id] = { back = back, max = from_max }   -- last: the steps above must not read as "it left"
    pcall(cover_now)
    return true
end

-- F11 again (or the app left fullscreen): back maximized if it was maximized, else where it was
-- (or the middle). `to_max` (SUPER + F): maximized either way.
local function float_unfullscreen(w, to_max)
    local id = window_id(w)
    local rec = id and float_fs[id]
    if id then
        float_fs[id] = nil              -- first: the steps below must not read as "it left"
    end
    local m = w.monitor or hl.get_active_monitor()
    local back = on_screen(m, rec and rec.back)
    fs_props(w, false)
    set_fullscreen_state(w, 0, 0)
    if rec and rec.max then
        float_on(w, max_box(m) or back or untiled_box(m))   -- SUPER + F still puts it back as before
    elseif to_max then
        if not float_maximize(w, back or untiled_box(m)) then
            float_on(w, back or untiled_box(m))
        end
    else
        float_on(w, back or untiled_box(m))
    end
    pcall(cover_now)                    -- the shell is back at once, with the window shrinking
end

-- the app left fullscreen by itself (Esc in a video), or Hyprland's fullscreen it went into from
-- there has ended: put it back. Only its "client" state changes then, which Hyprland reports
-- as a change of its rules, not of its fullscreen.
local function fs_left_later(w)
    local id = window_id(w)
    local rec = id and float_fs[id]
    if not rec or rec.leaving then
        return
    end
    local ok, state, client = pcall(function() return w.fullscreen, w.fullscreen_client end)
    if not ok or state ~= 0 or client ~= 0 then
        return
    end
    rec.leaving = true
    pcall(hl.timer, function()
        if float_fs[id] == rec then
            pcall(float_unfullscreen, w)
        end
    end, { timeout = 1, type = "oneshot" })
end

hl.on("window.update_rules", fs_left_later)
hl.on("window.fullscreen", function(w)
    fs_left_later(w)
    cover_maybe()
end)
hl.on("window.close", function(w)
    pcall(function() float_fs[w.address] = nil end)
    cover_maybe()
end)
hl.on("window.move_to_workspace", cover_maybe)
hl.on("workspace.active", cover_maybe)

-- Picture in picture (SUPER + Pause) ------------------------------------------------------
-- The focused window becomes a small window in the top-right corner of the window area (16:9,
-- PIP.WIDTH of the screen wide: a video while you do something else), floating and pinned:
-- Hyprland shows a pinned window on every workspace and draws it above every other window -
-- also over a fullscreen one (F11, a video's own fullscreen, a game) and over a window covering
-- the screen with tiling off. SUPER + Pause again puts it back: into its tile, or where it floated
-- (on a workspace without tiling: where it floated, else in the middle). Maximized or fullscreen
-- when it goes small, it comes out of that first (back: where it was before). SUPER + F or F11 on
-- it put it back too, then maximize it / make it fullscreen. Turning tiling on again (SUPER + Page
-- Down) leaves it be.
-- A sticky window takes the keyboard only from you: while the pointer is on it (a click focuses
-- it, as any window) or while it has the focus, it can be focused; otherwise it can't ("no_focus",
-- PIP.update_focus every POLL_MS): the focus keys skip it and a workspace you go to never gives it
-- the focus - on an empty one nothing has it (unless you had clicked it: then it keeps it).
-- SUPER + Pause on it (clicked) puts it back; so does SUPER + Pause with nothing focused (an empty
-- workspace) or SUPER + SHIFT + Pause anywhere, for the window made sticky last (PIP.key_back).
-- There is one sticky window at a time: SUPER + Pause on another window while one is sticky swaps
-- them - the sticky one goes where the other one is (into its tile, or where it floats), the other
-- one into the corner. What a sticky window goes back to (its tile, or where it floated) is also
-- kept in $XDG_RUNTIME_DIR/frameshell-sticky, so a reload of this file doesn't forget it (without
-- that, one on a tiled workspace goes back into the tiles). A window pinned some other way (hyprctl)
-- counts as sticky too; should there be more than one, each has its place: the first in the
-- top-right corner, the next under it and so on (a new column to the left once the screen is
-- full), each screen its own. They can't be moved or resized: dragged (SUPER + drag, or the
-- app's own title bar) or resized - also by the app - one goes straight back to its place
-- (PIP.arrange, every POLL_MS). One that goes back to normal or closes: the others move up.
-- (All in one table: the main chunk of a Lua file can have only 200 local variables.)
local PIP = {
    WIDTH = 0.25,               -- the width of one, as a part of the screen's
    windows = {},               -- [address] = { floating = true / false, box = where it was }
    order = {},                 -- their addresses, in the order they became small (their places)
    sized = {},                 -- [address] = { want = "WxH", tried, fits }: did it take its size
    -- is window `id` being carried to another workspace (SUPER + SHIFT + Left / Right, SUPER + SHIFT + 1 ...:
    -- pinned for the slide, it is no sticky window)? Set with `carrying` below (move_to_workspace)
    carried = function() return false end,
}

-- `w` is sticky: made small here, or pinned some other way (a pinned window floats)
function PIP.is(w)
    local id = window_id(w)
    if id and PIP.windows[id] then
        return true
    end
    local ok, pinned = pcall(function() return w.pinned end)
    return ok and pinned == true and not PIP.carried(id)
end

-- the place of the `i`-th (0, 1, 2 ...) sticky window on monitor `m`: down from the top-right
-- corner of the window area, a window gap apart, the window's ring inside it like a maximized
-- window's; once a column is full, the next one to the left (nil if the monitor can't tell)
function PIP.box(m, i)
    local ok, b = pcall(function()
        local a = window_area(m)
        if not a then
            return nil
        end
        local sw = screen_size(m)
        local okr, v = pcall(hl.get_config, "general.border_size")
        local ring = (okr and type(v) == "number" and v >= 0) and v or WINDOW_BORDER
        local w = math.floor(math.min(sw * PIP.WIDTH, a.w - 2 * ring) + 0.5)
        local h = math.floor(w * 9 / 16 + 0.5)
        if w < 100 or h < 60 then
            return nil
        end
        local stepX, stepY = w + 2 * ring + WINDOW_GAP, h + 2 * ring + WINDOW_GAP
        local rows = math.max(1, math.floor((a.h + WINDOW_GAP) / stepY))
        local col, row = math.floor((i or 0) / rows), (i or 0) % rows
        return {
            x = math.floor(a.x + a.w - ring - w - col * stepX + 0.5),
            y = math.floor(a.y + ring + row * stepY + 0.5),
            w = w, h = h,
            col = col, ring = ring,     -- (PIP.arrange: a column left of a wider one moves over)
        }
    end)
    return ok and b or nil
end

-- every sticky window to its place (see above); only the ones not there are moved
function PIP.arrange()
    local mine, others = {}, {}     -- [address] = window: made small here / pinned some other way
    for _, w in ipairs(hl.get_windows() or {}) do
        pcall(function()
            local id = window_id(w)
            if id and w.mapped == true and w.hidden ~= true and PIP.is(w) then
                if PIP.windows[id] then
                    mine[id] = w
                elseif w.floating then
                    others[#others + 1] = w
                end
            end
        end)
    end
    table.sort(others, function(a, b) return (window_id(a) or "") < (window_id(b) or "") end)
    local list = {}
    for _, id in ipairs(PIP.order) do
        if mine[id] then
            list[#list + 1] = mine[id]
        end
    end
    for _, w in ipairs(others) do
        list[#list + 1] = w
    end
    local count = {}                -- [monitor name] = how many have their place there so far
    local left = {}                 -- [monitor name] = { [column] = the left edge of its widest window }
    for _, w in ipairs(list) do
        pcall(function()
            local m = w.monitor or hl.get_active_monitor()
            local n = count[m.name] or 0
            count[m.name] = n + 1
            local b, cur, id = PIP.box(m, n), box_of(w), window_id(w)
            if not b or not cur or not id then
                return
            end
            -- one of these that is no longer pinned (moved off by something else) is pinned again,
            -- once (should Hyprland refuse, it is not asked over and over)
            local rec = PIP.windows[id]
            if rec and w.pinned ~= true and not rec.repinned and w.fullscreen == 0 then
                rec.repinned = true
                set_floating(w, true)
                hl.dispatch(hl.dsp.window.pin({ window = w, action = "enable" }))
                hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = "no_focus", value = "1" }))
                rec.no_focus = true
            elseif rec and w.pinned == true then
                rec.repinned = nil
            end
            -- An app that won't be that small (its smallest size is bigger) keeps its own size,
            -- right-aligned in its place: asked once, it never had it. One that had it is put back
            -- to it whenever it changes (a drag, the app).
            local want = b.w .. "x" .. b.h
            local st = PIP.sized[id]
            if not st or st.want ~= want then
                st = { want = want }
                PIP.sized[id] = st
            end
            local size_ok = math.abs(cur.w - b.w) <= 2 and math.abs(cur.h - b.h) <= 2
            if size_ok then
                st.fits = true
            end
            local refused = not size_ok and st.tried and not st.fits
            local cols = left[m.name] or {}
            left[m.name] = cols
            -- its column's right edge: the corner's, or a window gap left of the column before
            local right = b.x + b.w
            if b.col > 0 and cols[b.col - 1] then
                right = math.min(right, cols[b.col - 1] - WINDOW_GAP - 2 * b.ring)
            end
            local col, width = b.col, refused and cur.w or b.w
            b = { x = right - width, y = b.y, w = width, h = refused and cur.h or b.h }
            cols[col] = math.min(cols[col] or b.x, b.x)
            if not near(cur, b) then
                if not size_ok and not refused then
                    st.tried = true
                end
                float_on(w, b)
            end
        end)
    end
end

-- forget window `id` (back to normal, or closed)
function PIP.forget(id)
    if not id then
        return
    end
    PIP.windows[id] = nil
    PIP.sized[id] = nil
    for i = #PIP.order, 1, -1 do
        if PIP.order[i] == id then
            table.remove(PIP.order, i)
        end
    end
    PIP.save()
end

-- what the sticky windows go back to, kept over a reload of this file: one line each, in their
-- order - "address 0|1 0|1 x y w h" (it floated; tiling was off where it was; "-" for no place). In $XDG_RUNTIME_DIR, so it
-- goes with the session (the addresses do too).
PIP.FILE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/frameshell-sticky"

function PIP.save()
    pcall(function()
        local lines = {}
        for _, id in ipairs(PIP.order) do
            local r = PIP.windows[id]
            if r then
                local b = r.box
                local place = "-"
                if b and b.x and b.y and b.w and b.h then
                    place = string.format("%d %d %d %d", math.floor(b.x + 0.5), math.floor(b.y + 0.5),
                        math.floor(b.w + 0.5), math.floor(b.h + 0.5))
                end
                lines[#lines + 1] = string.format("%s %d %d %s", id, r.floating and 1 or 0, r.untiled and 1 or 0, place)
            end
        end
        local part = PIP.FILE .. ".part"
        local f = io.open(part, "w")
        if not f then
            return
        end
        f:write(table.concat(lines, "\n"), "\n")
        f:close()
        if not os.rename(part, PIP.FILE) then
            os.remove(part)
        end
    end)
end

-- (this file loaded again: the sticky windows still there, pinned, are known again)
function PIP.load()
    pcall(function()
        local f = io.open(PIP.FILE, "r")
        if not f then
            return
        end
        for line in f:lines() do
            pcall(function()
                local id, fl, un, rest = line:match("^(%S+) ([01]) ([01]) ?(.*)$")
                if not id then
                    id, fl, rest = line:match("^(%S+) ([01]) ?(.*)$")      -- (written before: no 0|1 for tiling)
                end
                if not id or PIP.windows[id] then
                    return
                end
                local w = hl.get_window("address:" .. id)
                if w and window_id(w) == id and w.pinned == true then
                    local x, y, bw, bh = (rest or ""):match("^(-?%d+) (-?%d+) (%d+) (%d+)$")
                    PIP.windows[id] = {
                        floating = fl == "1",
                        untiled = un == "1",
                        box = x and { x = tonumber(x), y = tonumber(y), w = tonumber(bw), h = tonumber(bh) } or nil,
                    }
                    PIP.order[#PIP.order + 1] = id
                end
            end)
        end
        f:close()
    end)
    PIP.save()                                  -- (the ones gone are dropped)
end

-- back from picture in picture (see above)
function PIP.off(w)
    local id = window_id(w)
    local rec = id and PIP.windows[id]
    PIP.forget(id)
    hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = "no_focus", value = "unset" }))
    hl.dispatch(hl.dsp.window.pin({ window = w, action = "disable" }))
    local m = w.monitor or hl.get_active_monitor()
    -- The workspace it goes back to decides, as it is now (tiling may have been switched since it
    -- went sticky): with tiling off there it floats - where it floated, else in the middle; with
    -- tiling on it is tiled, unless it floated on a tiled workspace by itself (a dialog: rec.untiled
    -- false) - one that floated only because tiling was off where it was goes into the tiles.
    local ok, here = pcall(function() return untiled[PIP.workspace_of(w)] == true end)
    local untiled_here = ok and here
    if not untiled_here and not (rec and rec.floating and not rec.untiled) then
        set_floating(w, false)                  -- into the tiles (also when where it was isn't known)
    else
        float_on(w, on_screen(m, rec and rec.box) or untiled_box(m))
    end
    pcall(PIP.arrange)                          -- the others move up
    hl.dispatch(hl.dsp.focus({ window = w }))   -- a normal window again: it has the focus
end

-- the workspace window `w` is on: a pinned (sticky) window is on the one shown on its screen -
-- the one you are on, if Hyprland's own idea of it lags
function PIP.workspace_of(w)
    local ok, pinned, ws = pcall(function() return w.pinned == true, w.workspace end)
    if ok and not pinned and ws and ws.id then
        return ws.id
    end
    local cur = hl.get_active_workspace()
    local okm, same = pcall(function() return not w.monitor or not cur.monitor or w.monitor.name == cur.monitor.name end)
    if cur and (not okm or same) then
        return cur.id
    end
    return ok and ws and ws.id or (cur and cur.id)
end

-- workspace `id` has no window but sticky ones (none at all, or it doesn't exist yet)
function PIP.nothing_on(id)
    for _, o in ipairs(hl.get_workspace_windows(id) or {}) do
        local ok, other = pcall(function() return o.mapped == true and o.hidden ~= true and not PIP.is(o) end)
        if ok and other then
            return false
        end
    end
    return true
end

-- the window focused last on the workspace you are on that is not sticky (nil: none)
function PIP.last_used()
    local cur = hl.get_active_workspace()
    local best, rank
    for _, o in ipairs(cur and hl.get_workspace_windows(cur.id) or {}) do
        pcall(function()
            if o.mapped == true and o.hidden ~= true and not PIP.is(o) then
                local r = o.focus_history_id        -- 0 = focused last; -1 = never
                r = (type(r) == "number" and r >= 0) and r or math.huge
                if not best or r < rank then
                    best, rank = o, r
                end
            end
        end)
    end
    return best
end

function PIP.on(w)
    local id = window_id(w)
    local m = w.monitor or hl.get_active_monitor()
    if not id or not PIP.box(m, 0) then
        return
    end
    -- out of maximize / fullscreen first; where it goes back to is where it was before that
    local back = nil
    pcall(function()
        if in_float_fs(w) then
            local fs = float_fs[id]
            back = fs and not fs.max and fs.back or nil
            float_unfullscreen(w)               -- covering the screen (F11 with tiling off)
        end
        if at_max_box(w) then
            back = back or float_max[id]
            float_max[id] = nil                 -- maximized (SUPER + F with tiling off)
        end
        if w.fullscreen ~= 0 then
            set_fullscreen_state(w, 0, 0)       -- Hyprland's maximize / fullscreen
            if w.fullscreen_client ~= 0 then
                set_fullscreen_state(w, 0, 0)
            end
        end
    end)
    local floating = w.floating == true
    -- one sticky window at a time: the one there now swaps places with this one - it goes where
    -- this one is (tiled beside it - the focused window - it gets its whole tile once this one
    -- floats off; or where this one floats), this one into the corner
    local other = PIP.current(id)
    if other then
        PIP.forget(window_id(other))
        hl.dispatch(hl.dsp.window.set_prop({ window = other, prop = "no_focus", value = "unset" }))
        hl.dispatch(hl.dsp.window.pin({ window = other, action = "disable" }))
        local okh, here = pcall(function() return untiled[PIP.workspace_of(w)] == true end)
        if floating or (okh and here) then
            float_on(other, box_of(w) or untiled_box(m))
        else
            set_floating(other, false)
        end
    end
    local okw, was_untiled = pcall(function() return untiled[PIP.workspace_of(w)] == true end)
    PIP.windows[id] = { floating = floating, untiled = okw and was_untiled or false,
                        box = back or (floating and box_of(w)) or nil }
    PIP.order[#PIP.order + 1] = id
    PIP.save()
    set_floating(w, true)
    hl.dispatch(hl.dsp.window.pin({ window = w, action = "enable" }))
    hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = "no_focus", value = "1" }))
    PIP.windows[id].no_focus = true
    PIP.arrange()                               -- its place: after the others
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w }))
    -- the keyboard goes to the window it swapped with (in its place now), else back to the window
    -- used last here (none: it stays until you go elsewhere)
    local o = other or PIP.last_used()
    if o and window_id(o) then
        hl.dispatch(hl.dsp.focus({ window = "address:" .. window_id(o) }))
    end
    pcall(cover_now)
end

-- the sticky window there is now, other than window `except` (nil: none) - made sticky here
-- first, else pinned some other way
function PIP.current(except)
    for i = #PIP.order, 1, -1 do
        local id = PIP.order[i]
        if id ~= except then
            local ok, w = pcall(hl.get_window, "address:" .. id)
            if ok and w and window_id(w) == id then
                return w
            end
        end
    end
    for _, w in ipairs(hl.get_windows() or {}) do
        local ok, yes = pcall(function()
            return window_id(w) ~= except and w.mapped == true and w.floating and PIP.is(w)
        end)
        if ok and yes then
            return w
        end
    end
    return nil
end

-- the window made sticky last (nil: none)
function PIP.last_made()
    for i = #PIP.order, 1, -1 do
        local ok, w = pcall(hl.get_window, "address:" .. PIP.order[i])
        if ok and w and window_id(w) == PIP.order[i] then
            return w
        end
    end
    return nil
end

-- SUPER + SHIFT + Pause: the window made sticky last goes back
function PIP.key_back()
    local w = PIP.last_made()
    if w then
        pcall(PIP.off, w)
    end
end

function PIP.key()
    local w = hl.get_active_window()
    if not w then
        PIP.key_back()                          -- nothing focused (an empty workspace): the last one back
    elseif PIP.is(w) then
        pcall(PIP.off, w)
    else
        pcall(PIP.on, w)
    end
end

-- Each sticky window can be focused only while the pointer is on it or it has the focus (see
-- above); without the pointer's position (an older Hyprland: no hl.get_cursor_pos) always, as any
-- window. Only a change is handed to Hyprland.
function PIP.update_focus()
    local okc, c = pcall(hl.get_cursor_pos)
    local cx = okc and type(c) == "table" and (c.x or c[1]) or nil
    local cy = okc and type(c) == "table" and (c.y or c[2]) or nil
    local active = window_id(hl.get_active_window())
    for id, rec in pairs(PIP.windows) do
        pcall(function()
            local w = hl.get_window("address:" .. id)
            if not w or window_id(w) ~= id then
                return
            end
            local b = box_of(w)
            local over = cx == nil or (b ~= nil and cx >= b.x and cx < b.x + b.w and cy >= b.y and cy < b.y + b.h)
            local want = not (over or active == id)         -- no_focus while neither
            if rec.no_focus ~= want then
                rec.no_focus = want
                hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = "no_focus", value = want and "1" or "unset" }))
            end
        end)
    end
end

hl.on("window.open_early", function(w) pcall(function() PIP.forget(w.address) end) end)   -- (addresses are reused)
hl.on("window.close", function(w) pcall(function() PIP.forget(w.address) end) end)
-- dragged or resized (also by the app), one closed, a screen changed: each back to its place
hl.timer(function()
    pcall(PIP.arrange)
    pcall(PIP.update_focus)
end, { timeout = POLL_MS, type = "repeat" })
PIP.load()

-- SUPER + F: there like that, elsewhere Hyprland's maximize (toggle_maximize above)
local function maximize_key()
    local w = hl.get_active_window()
    if not w then
        return
    end
    if PIP.is(w) then
        pcall(PIP.off, w)                   -- picture in picture: back first
    end
    local ok, here, state = pcall(function()
        return w.workspace ~= nil and untiled[w.workspace.id] == true, w.fullscreen
    end)
    local done = false
    if ok and here and in_float_fs(w) then
        pcall(float_unfullscreen, w, true)                      -- covering the screen -> maximized
        done = true
    elseif ok and here and state == 0 then
        if at_max_box(w) then
            pcall(float_unmaximize, w)
            done = true
        else
            local ok2, res = pcall(float_maximize, w)
            done = ok2 and res == true
        end
    elseif ok and here and type(state) == "number" and state >= 2 and not FULLSCREEN_LIKE_TILE then
        local ok2, res = pcall(float_max_from_fullscreen, w)   -- fullscreen -> maximized
        done = ok2 and res == true
    end
    if not done then
        toggle_maximize()
    end
end

-- F11: there like that, elsewhere Hyprland's fullscreen (toggle_fullscreen above)
local function fullscreen_key()
    local w = hl.get_active_window()
    if not w then
        return
    end
    if PIP.is(w) then
        pcall(PIP.off, w)                   -- picture in picture: back first
    end
    local ok, here, state = pcall(function()
        return w.workspace ~= nil and untiled[w.workspace.id] == true, w.fullscreen
    end)
    local done = false
    if ok and here and not FULLSCREEN_LIKE_TILE then
        if in_float_fs(w) then
            pcall(float_unfullscreen, w)
            done = true
        elseif state == 0 then
            local ok2, res = pcall(float_fullscreen, w)
            done = ok2 and res == true
        end
    end
    if not done then
        toggle_fullscreen()
    end
end

-- A window that gets Hyprland's maximize there anyway (F11 back to maximized, a maximized window
-- that was fullscreen when tiling went off) is turned into this one a moment later.
local function hypr_max_untiled(w)
    local ok, yes = pcall(function()
        return w.mapped == true and w.fullscreen == 1 and (w.fullscreen_client or 0) < 2
            and w.workspace ~= nil and untiled[w.workspace.id] == true
            and max_box(w.monitor) ~= nil
    end)
    return ok and yes == true
end

hl.on("window.fullscreen", function(w)
    if not hypr_max_untiled(w) then
        return
    end
    pcall(hl.timer, function()
        if hypr_max_untiled(w) then
            pcall(float_max_from_fullscreen, w)
        end
    end, { timeout = 1, type = "oneshot" })
end)

-- Tiling off: the focused window comes to the front. On a workspace without tiling the window
-- that gets the focus - clicked, the pointer moving onto it ("Focus on cursor"), the keys, the
-- app switcher, the dock, the island, an app asking for it, the focus falling to it when another
-- window closes - comes up over the other windows there. Not over a window maximized (SUPER + F)
-- or covering the screen (F11) there: it goes right under that one, which stays in front (a
-- maximized one under an F11 one too). Except a window you go to yourself - with the keys
-- (SUPER + arrow keys) or picked in the app switcher, the dock or the island - and a window that
-- has just opened: those come in front of everything, as over Hyprland's maximize. Hyprland's own
-- fullscreen there (an app going fullscreen by itself: a game, a video's fullscreen button) is left
-- to Hyprland, and a sticky (pinned) window is in front anyway. And a click / drag may have
-- changed what covers a screen.
local FOCUS_BY_KEY, FOCUS_BY_DISPATCH = 2, 3    -- Hyprland's focus reasons (keybind, focus dispatch)

do  -- (in a block: the main chunk of a Lua file can have only 200 local variables)
local RAISE_NEW_MS = 1500                        -- a window this new comes in front of everything
local raise_new = {}                             -- [address] = true for a moment after it opens

local function mark_new(w)
    pcall(function()
        local id = w.address
        if not id then
            return
        end
        raise_new[id] = true
        hl.timer(function() raise_new[id] = nil end, { timeout = RAISE_NEW_MS, type = "oneshot" })
    end)
end
hl.on("window.open_early", mark_new)            -- (before it takes the focus)
hl.on("window.open", mark_new)
hl.on("window.close", function(w)
    pcall(function() raise_new[w.address] = nil end)
end)

local function raise(o)
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = o }))
end

hl.on("window.active", function(w, reason)
    cover_maybe()
    local picked = reason == FOCUS_BY_KEY or reason == FOCUS_BY_DISPATCH
    pcall(hl.timer, function()
        pcall(function()
            local ws = w.workspace
            if w.mapped ~= true or not w.floating or not ws or not untiled[ws.id] then
                return
            end
            if w.pinned == true or w.fullscreen ~= 0 then
                return                                  -- sticky: in front anyway; Hyprland's fullscreen: its own
            end
            -- still the focused one (the focus may have moved on in the meantime)
            local a = hl.get_active_window()
            if not a or a.address ~= w.address then
                return
            end
            local over_all = picked or raise_new[w.address] == true
            -- what stays in front of it: an F11 one over anything, a maximized one over a window
            -- that is neither
            local w_fs = covering(w)
            local w_max = not w_fs and at_max_box(w)
            local stay = {}
            for _, o in ipairs(hl.get_workspace_windows(ws.id) or {}) do
                if o.address ~= w.address and o.mapped == true and o.hidden ~= true and o.pinned ~= true then
                    if o.fullscreen ~= 0 then
                        return                          -- Hyprland's own fullscreen here: leave it be
                    end
                    if not w_fs then
                        local o_fs = covering(o)
                        if o_fs or (not w_max and at_max_box(o)) then
                            stay[#stay + 1] = { win = o, fs = o_fs }
                        end
                    end
                end
            end
            raise(w)
            if over_all then
                return
            end
            -- back in front of it: the maximized ones first, the F11 ones over them
            for _, c in ipairs(stay) do
                if not c.fs then
                    raise(c.win)
                end
            end
            for _, c in ipairs(stay) do
                if c.fs then
                    raise(c.win)
                end
            end
        end)
    end, { timeout = 1, type = "oneshot" })
end)
end

-- Tiling on again: the tiles come back as they were -----------------------------------
-- When tiling goes off, the layout of the tiles is remembered (per workspace), and when it goes
-- on again the windows are tiled back into that same layout - the same places, the same sizes -
-- however you moved them around meanwhile. A window closed, minimized or moved to another
-- workspace meanwhile is left out (its neighbour takes its room, as when a tile closes); a window
-- that came in meanwhile is tiled after the others, the usual way (on the right of the focused
-- one). Turning tiling off again remembers the layout anew. REMEMBER_TILES.on = false: off.
--
-- How: Hyprland can't be handed a layout, so it is built again the way dwindle builds one -
-- one split at a time. The tiles are read as dwindle's tree of splits (every split is a straight
-- line across its part of the screen that no window crosses), with each split's ratio. Then the
-- first window is tiled alone (it fills the screen), and for every split, from the whole screen
-- down to the smallest, the first window of its second half is tiled into the window that holds
-- its whole part now, with "preselect" (right / below) and that split's ratio as
-- default_split_ratio (the same way as "EQUAL-SIZED NEW TILES" above).
local REMEMBER_TILES = { on = true, trees = {} }    -- on = false: off. trees: [workspace id] = the remembered tree
local with_tiles_laid_out           -- (below: "Tiles under a maximized / fullscreen window")

do
    -- The tree of `items` ({ id, box } each, the windows' boxes) in `R`, the box dwindle gives
    -- them all (the windows plus their gaps): a window is { id }, a split { dir = "r" (side by
    -- side) or "d" (one above the other), ratio, a = the left / top half, b = the right / bottom
    -- half }. nil if the windows can't be split like that (not a dwindle layout).
    --
    -- A split is a line across the part with the windows on one side ending exactly one gap
    -- before the windows on the other side start - not merely a line no window crosses: two
    -- splits a few pixels apart (the top row split at one place, the bottom row a bit further
    -- right) leave such a line too, but there the windows are less than a gap apart. The gap
    -- `G` is measured, not taken from the settings: the widest of those lines in the whole
    -- screen is always a real split (so a border or a rounding can't throw it off).
    --
    -- The same picture can come from more than one tree (three columns are "A | (B | C)" or
    -- "(A | B) | C"). Every line across the part that no window crosses is a possible split; the
    -- one whose halves are closest to equal is tried first (dwindle cuts a window in two equal
    -- halves unless you resize), on the side dwindle splits that part first (side by side when it
    -- is wider than tall), and the next one if it would need a ratio dwindle can't take
    -- (0.1 - 1.9) somewhere further down.
    local budget = 0
    local function split_tree(items, R, lo, hi, G)
        if #items == 1 then
            return { id = items[1].id }
        end
        budget = budget - 1
        if budget < 0 then
            return nil                              -- (a strange layout: no endless search)
        end
        local cuts = {}
        for n, pos in ipairs(R.w >= R.h and { "x", "y" } or { "y", "x" }) do
            local len = pos == "x" and "w" or "h"
            local sorted = {}
            for i, it in ipairs(items) do
                sorted[i] = it
            end
            table.sort(sorted, function(p, q)
                if p.box[pos] ~= q.box[pos] then
                    return p.box[pos] < q.box[pos]
                end
                return p.id < q.id
            end)
            local far = -math.huge                  -- where the windows before the line end
            for i = 1, #sorted - 1 do
                far = math.max(far, sorted[i].box[pos] + sorted[i].box[len])
                local near_edge = sorted[i + 1].box[pos]   -- the first window after it starts
                if far <= near_edge then
                    -- the line: the first half's windows end `hi` before it, the second's start
                    -- `lo` after it (gaps_in); taken from both sides, so a rounding cancels out
                    local at = (far + hi + near_edge - lo) / 2
                    local ratio = 2 * (at - R[pos]) / R[len]
                    cuts[#cuts + 1] = { pos = pos, len = len, at = at, ratio = ratio, n = n, i = i, sorted = sorted,
                                        gap = near_edge - far }
                end
            end
        end
        if G == nil then                            -- the whole screen: the gap is its widest line
            for _, c in ipairs(cuts) do
                G = math.max(G or c.gap, c.gap)
            end
        end
        table.sort(cuts, function(p, q)
            if p.n ~= q.n then
                return p.n < q.n
            end
            local dp, dq = math.abs(p.ratio - 1), math.abs(q.ratio - 1)
            if dp ~= dq then
                return dp < dq
            end
            return p.at < q.at
        end)
        for _, c in ipairs(cuts) do
            if G and c.gap >= G - 1 and c.ratio >= 0.1 and c.ratio <= 1.9 then
                local ra, rb = {}, {}
                for k, v in pairs(R) do
                    ra[k], rb[k] = v, v
                end
                ra[c.len] = c.at - R[c.pos]
                rb[c.pos] = c.at
                rb[c.len] = R[c.pos] + R[c.len] - c.at
                local first, second = {}, {}
                for k, it in ipairs(c.sorted) do
                    if k <= c.i then
                        first[#first + 1] = it
                    else
                        second[#second + 1] = it
                    end
                end
                local a = split_tree(first, ra, lo, hi, G)
                local b = a and split_tree(second, rb, lo, hi, G)
                if b then
                    return { dir = c.pos == "x" and "r" or "d", ratio = c.ratio, a = a, b = b }
                end
            end
        end
        return nil
    end

    -- Tiling off: remember the tiles of workspace `ws_id` as they are now (call it with the
    -- tiles laid out)
    function REMEMBER_TILES.remember(ws_id)
        REMEMBER_TILES.trees[ws_id] = nil
        if not REMEMBER_TILES.on then
            return
        end
        local items = {}
        local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
        for _, o in ipairs(hl.get_workspace_windows(ws_id) or {}) do
            pcall(function()
                local id = window_id(o)
                local b = id and o.mapped == true and o.hidden ~= true and not o.floating and box_of(o)
                if b and b.w > 0 and b.h > 0 then
                    items[#items + 1] = { id = id, box = b }
                    x0, y0 = math.min(x0, b.x), math.min(y0, b.y)
                    x1, y1 = math.max(x1, b.x + b.w), math.max(y1, b.y + b.h)
                end
            end)
        end
        if #items == 0 then
            return
        end
        -- the box dwindle lays them out in: the work area, which the gap to the frame (gaps_out)
        -- is already taken off - a window at its edge has no gap there, only its border (every
        -- window is inset by its border on all sides), so around them: the border
        local okb, v = pcall(hl.get_config, "general.border_size")
        local ring = (okb and type(v) == "number" and v >= 0) and v or WINDOW_BORDER
        local g = WINDOW_GAP
        local lo = math.floor(g / 2)                -- the halves of gap_config(): left / top ...
        local hi = g - lo                           -- ... and right / bottom
        local R = { x = x0 - ring, y = y0 - ring, w = (x1 - x0) + 2 * ring, h = (y1 - y0) + 2 * ring }
        budget = 2000
        local ok, tree = pcall(split_tree, items, R, lo, hi)
        if ok and tree then
            REMEMBER_TILES.trees[ws_id] = tree
        end
    end

    -- the tree without the windows not in `present` (a split that lost a half is its other half,
    -- as when a tile closes)
    local function prune_tree(node, present)
        if node.id then
            return present[node.id] and node or nil
        end
        local a, b = prune_tree(node.a, present), prune_tree(node.b, present)
        if a and b then
            return { dir = node.dir, ratio = node.ratio, a = a, b = b }
        end
        return a or b
    end

    local function first_leaf(node)
        while not node.id do
            node = node.a
        end
        return node.id
    end

    -- a point of box `b` that no floating window of workspace `ws_id` covers (its middle if
    -- there is none)
    local function open_spot(ws_id, b)
        local floats = {}
        for _, o in ipairs(hl.get_workspace_windows(ws_id) or {}) do
            pcall(function()
                if o.mapped == true and o.floating and o.hidden ~= true then
                    floats[#floats + 1] = box_of(o)
                end
            end)
        end
        local steps = { 0.5, 0.25, 0.75, 0.1, 0.9 }
        for _, fy in ipairs(steps) do
            for _, fx in ipairs(steps) do
                local x, y = math.floor(b.x + b.w * fx), math.floor(b.y + b.h * fy)
                local covered = false
                for _, f in ipairs(floats) do
                    if x >= f.x - 4 and x < f.x + f.w + 4 and y >= f.y - 4 and y < f.y + f.h + 4 then
                        covered = true
                        break
                    end
                end
                if not covered then
                    return x, y
                end
            end
        end
        return math.floor(b.x + b.w / 2), math.floor(b.y + b.h / 2)
    end

    -- Tile the floating window `new_id` into the tiled window `rep_id` (addresses): `dir` "r" =
    -- on its right, "d" = below it, `ratio` = the split's ratio. Dwindle splits the focused tiled
    -- window (use_active_for_splits), else the one under the pointer - so both are that window.
    -- Then where it went is checked; anywhere else, it is done once more (as in tile_at_side).
    local function split_into(ws_id, rep_id, new_id, dir, ratio)
        local rep_sel, new_sel = "address:" .. rep_id, "address:" .. new_id
        local function tile()
            local rep = hl.get_window(rep_sel)
            local before = rep and box_of(rep)
            if before then
                local x, y = open_spot(ws_id, before)
                hl.dispatch(hl.dsp.cursor.move({ x = x, y = y }))
            end
            hl.dispatch(hl.dsp.focus({ window = rep_sel }))
            hl.dispatch(hl.dsp.layout("preselect " .. dir))
            set_split_ratio(ratio)
            set_floating(new_sel, false)
            return before
        end
        local before = tile()
        local ok, right = pcall(function()
            local r, n = box_of(hl.get_window(rep_sel)), box_of(hl.get_window(new_sel))
            if not before or not r or not n then
                return true
            end
            local function eq(p, q)
                return math.abs(p - q) <= 3
            end
            if dir == "r" then  -- the same top and bottom; it keeps the left edge, the new one gets the right one
                return eq(r.y, before.y) and eq(n.y, before.y) and eq(r.y + r.h, before.y + before.h)
                    and eq(n.y + n.h, before.y + before.h) and eq(r.x, before.x)
                    and eq(n.x + n.w, before.x + before.w) and n.x >= r.x + r.w
            else                -- the same left and right; it keeps the top edge, the new one gets the bottom one
                return eq(r.x, before.x) and eq(n.x, before.x) and eq(r.x + r.w, before.x + before.w)
                    and eq(n.x + n.w, before.x + before.w) and eq(r.y, before.y)
                    and eq(n.y + n.h, before.y + before.h) and n.y >= r.y + r.h
            end
        end)
        if ok and not right then
            set_floating(new_sel, true)
            tile()
        end
    end

    -- every split of `node`, from the biggest down: its second half's first window goes into
    -- the window that holds the whole part now (its first half's first window)
    local function rebuild(ws_id, node)
        if node.id then
            return
        end
        split_into(ws_id, first_leaf(node.a), first_leaf(node.b), node.dir, node.ratio)
        rebuild(ws_id, node.a)
        rebuild(ws_id, node.b)
    end

    -- Tiling on: tile `list` (the workspace's floating windows) back into the remembered layout.
    -- The ones that weren't in it stay floating (the caller tiles them the usual way). Only on
    -- the workspace on screen ("preselect" belongs to it) with no tiled window there yet.
    function REMEMBER_TILES.restore(ws_id, list)
        local tree = REMEMBER_TILES.trees[ws_id]
        REMEMBER_TILES.trees[ws_id] = nil
        local ws = hl.get_active_workspace()
        if not tree or not REMEMBER_TILES.on or not ws or ws.id ~= ws_id then
            return
        end
        local present = {}
        for _, w in ipairs(list) do
            local id = window_id(w)
            if id then
                present[id] = true
            end
        end
        tree = prune_tree(tree, present)
        if not tree then
            return
        end
        for _, o in ipairs(hl.get_workspace_windows(ws_id) or {}) do
            local ok, tiled = pcall(function() return o.mapped == true and not o.floating end)
            if ok and tiled then
                return
            end
        end
        local active_id = window_id(hl.get_active_window())
        local cursor = hl.get_cursor_pos()
        pcall(function()
            set_floating("address:" .. first_leaf(tree), false)    -- alone: it fills the screen
            rebuild(ws_id, tree)
        end)
        pcall(set_split_ratio, 1.0)
        -- the pointer and the focus back where they were (you don't see them move)
        pcall(function()
            if cursor then
                hl.dispatch(hl.dsp.cursor.move({ x = cursor.x, y = cursor.y }))
            end
            if active_id and hl.get_window("address:" .. active_id) then
                hl.dispatch(hl.dsp.focus({ window = "address:" .. active_id }))
            end
        end)
    end

end

-- SUPER + Page Down: tiling off / on for the workspace you are on (`ws_id`, on monitor `m`).
-- Off: every window floats in the middle; a maximized one stays maximized and one in Hyprland's
-- fullscreen covers the screen (both as floating windows: "Maximize / Fullscreen on a workspace
-- without tiling" above) - in front of the others, which stay under it.
-- On: every window is tiled again - into the layout it had when tiling went off ("Tiling on
-- again" above); one maximized or covering the screen like that gets Hyprland's maximize /
-- fullscreen.
local function toggle_workspace_tiling(ws_id, m)
    local off = not untiled[ws_id]
    if off then
        -- the layout to come back to (with a maximized / fullscreen window there, read with the
        -- tiles laid out: under it Hyprland leaves them as they were)
        pcall(with_tiles_laid_out, ws_id, function()
            REMEMBER_TILES.remember(ws_id)
        end)
    end
    untiled[ws_id] = off or nil
    save_untiled()
    local box = off and untiled_box(m)
    local front = {}            -- tiling off: maximized / fullscreen, done after the others (in front of them)
    local maximize, fullscreen = {}, {}
    local to_tile = {}          -- tiling on: the windows to tile, once all are ready
    for _, w in ipairs(hl.get_workspace_windows(ws_id) or {}) do
        if off then
            pcall(function()
                if hypr_max_untiled(w) or (not w.floating and is_real_fullscreen(w)) then
                    front[#front + 1] = w
                elseif not w.floating then
                    if w.fullscreen ~= 0 then
                        set_fullscreen_state(w, 0, 0)    -- fullscreen like a tile (FULLSCREEN_LIKE_TILE): out of it
                    end
                    float_on(w, box)
                end
            end)
        elseif w.floating and not PIP.is(w) then
            -- tiled again (not one in picture in picture); one maximized or covering the screen
            -- like that gets Hyprland's maximize / fullscreen (below)
            if in_float_fs(w) then
                local rec = float_fs[window_id(w) or ""]
                fullscreen[#fullscreen + 1] = { w = w, max = rec ~= nil and rec.max == true }
                -- the window goes on into Hyprland's own fullscreen, which fades the shell out:
                -- the shell stays hidden meanwhile (not told "no longer covered", or it would
                -- fade in for a moment, over the window, just before Hyprland fades it out)
                pcall(function()
                    hold_cover((w.monitor or m).name, 350)
                end)
                pcall(float_unfullscreen, w)
            elseif at_max_box(w) then
                maximize[#maximize + 1] = w
            end
            to_tile[#to_tile + 1] = w
        end
    end
    if not off then
        -- back into the remembered layout; whatever wasn't in it (or is still floating should
        -- that not work out) is tiled the usual way
        pcall(REMEMBER_TILES.restore, ws_id, to_tile)
        for _, w in ipairs(to_tile) do
            pcall(function()
                local id = window_id(w)
                local now = id and hl.get_window("address:" .. id)
                if now and now.floating then
                    set_floating(now, false)
                end
            end)
        end
    end
    for _, w in ipairs(front) do
        pcall(function()
            if hypr_max_untiled(w) then
                float_max_from_fullscreen(w, box or nil)
            elseif not fullscreen_to_float(w, box or nil) then
                float_on(w, nil)
            end
        end)
    end
    if #front > 0 then
        -- and once more a moment later, should anything have come up over them meanwhile
        pcall(hl.timer, function()
            for _, w in ipairs(front) do
                pcall(function()
                    if w.mapped == true and (at_max_box(w) or covering(w)) then
                        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w }))
                    end
                end)
            end
        end, { timeout = 1, type = "oneshot" })
    end
    for _, w in ipairs(maximize) do
        pcall(set_fullscreen_state, w, 1, FULLSCREEN_LIKE_TILE and 0 or 1)
    end
    for _, f in ipairs(fullscreen) do
        if f.max then
            pcall(set_fullscreen_state, f.w, 1, 1)    -- maximized first: F11 goes back to it
            pcall(set_fullscreen_state, f.w, 3, 3)
        else
            pcall(set_fullscreen_state, f.w, 2, 2)
        end
    end
end

-- The key. With a window in Hyprland's fullscreen there, tiling off waits a moment: the shell
-- (hidden by Hyprland for it) is hidden first, at once (hold_cover), so it does not show for a
-- moment as that fullscreen ends (fullscreen_to_float). Pressed again meanwhile: nothing.
local TOGGLE_WAIT = 60
local toggle_waiting = {}   -- [workspace id] = true while a press waits

local function toggle_tiling_key()
    local ws = hl.get_active_workspace()
    local m = hl.get_active_monitor()
    if not ws or not m or toggle_waiting[ws.id] then
        return
    end
    local id = ws.id
    if not untiled[id] then
        local fs = false
        for _, w in ipairs(hl.get_workspace_windows(id) or {}) do
            pcall(function()
                if not w.floating and is_real_fullscreen(w) then
                    fs = true
                end
            end)
        end
        if fs and hold_cover(m.name, TOGGLE_WAIT + 400, true) then
            toggle_waiting[id] = true
            local queued = pcall(hl.timer, function()
                toggle_waiting[id] = nil
                pcall(toggle_workspace_tiling, id, m)
            end, { timeout = TOGGLE_WAIT, type = "oneshot" })
            if queued then
                return
            end
            toggle_waiting[id] = nil
        end
    end
    toggle_workspace_tiling(id, m)
end

-- windows that float on their own (dialogs, pickers: floating as they open), by address -
-- a minimized one comes back floating, whatever workspace it was on (frameshell_restore)
local floats_on_own = {}

-- a window opened there (that would be tiled) floats in the middle too; dialogs and helpers
-- that float on their own keep their size
hl.on("window.open", function(w)
    pcall(function()
        floats_on_own[w.address] = w.floating or nil
    end)
    local ok, id = pcall(function() return w.workspace and w.workspace.id end)
    if ok and id and untiled[id] and not w.floating then
        pcall(function()
            local m = w.monitor or hl.get_active_monitor()
            float_on(w, w.fullscreen == 0 and untiled_box(m) or nil)
        end)
        -- an app opened there while a window covers the screen (F11): that one leaves fullscreen,
        -- so the new window is not hidden behind it (it stays in front: it came up as it floated)
        for _, o in ipairs(hl.get_workspace_windows(id) or {}) do
            pcall(function()
                if o.address == w.address or o.mapped ~= true then
                    return
                end
                if in_float_fs(o) then
                    float_unfullscreen(o)
                elseif is_real_fullscreen(o) then
                    set_fullscreen_state(o, 0, 0)        -- (an app's own fullscreen there)
                end
            end)
        end
    end
end)

-- A window opening into the tiles of a workspace with a maximized window (SUPER + F): Hyprland
-- ends that maximize anyway once the new window is in (misc:on_focus_under_fullscreen), but it
-- places the new window first - and while a window is maximized, Hyprland does not update the
-- tiles' sizes (a window closed or minimized beside it leaves its tile half the size), so the
-- new window could open under it instead of beside it. Ended first, the new window opens where
-- it would without the maximize: on the right (below only in a tall tile). Not for a window
-- that opens floating (a dialog stays over the maximized one), and not for F11.
hl.on("window.open_early", function(w)
    pcall(function()
        if w.floating then
            return
        end
        local ws = w.workspace
        if not ws or untiled[ws.id] then
            return
        end
        for _, o in ipairs(hl.get_workspace_windows(ws.id) or {}) do
            pcall(function()
                if o.address ~= w.address and not o.floating and o.fullscreen == 1
                    and (o.fullscreen_client or 0) < 2 then
                    set_fullscreen_state(o, 0, 0)
                end
            end)
        end
    end)
end)

-- Tiling off stays with the workspace number also once the workspace is empty: Hyprland removes
-- an empty workspace you leave (moving its last window out, say) and makes it again when you go
-- back - it is still without tiling then, until SUPER + Page Down (or Hyprland restarting).

-- App switcher on SUPER + Space (drawn by the shell). Hold SUPER and tap Space to walk through
-- the apps (most recently used first); let go of SUPER to switch. The shell notices the SUPER
-- release itself once it holds the keyboard; the release binds below cover the moment before.
-- They only call the shell when Space was really pressed, not after every SUPER shortcut.
local switching = false

local function switcher_next()
    switching = true
    hl.exec_cmd(qs .. " ipc call switcher next")
end

local function switcher_release()
    if switching then
        switching = false
        hl.exec_cmd(qs .. " ipc call switcher release")
    end
end
launcher_immediate[switcher_next] = true
switcher_keys[switcher_next] = true


-- Workspace to the left / right at the edge of the screen ------------------------
-- SUPER + Left / Right focus the window to the left / right, and when there is no window
-- that way (you are at the edge of the screen, or the workspace is empty) they go on to the
-- workspace to the left / right. On a maximized or fullscreen (F11) window they go on to the
-- workspace at once - not to the windows under it.
-- Going to a workspace without tiling (SUPER + Left / Right, SUPER + 1…5) with a window maximized or
-- covering the screen there, that window gets the focus - not the one you were on there last,
-- which may be under it. (On a tiled workspace Hyprland does that itself.)
-- SUPER + SHIFT + Left / Right do the same for moving: they move the window left / right, and when it
-- is already at the edge (no window beside it that way) they carry it on to the workspace to
-- the left / right, and you go with it. A floating window (every window on a workspace
-- without tiling) is carried on to the workspace to the left / right at once.
-- Both stop at workspace 1 and at workspaceMax (Config.qml, 5: the last workspace) - at 10 with
-- the shell's "10 workspaces" (the Settings app's Island page, kept in
-- ~/.local/state/frameshell/experimental.json; a switch while Hyprland runs: frameshell_workspaces).
local WORKSPACE_MAX = shell_state("experimental.json", "tenWorkspaces", false) and 10
    or math.max(1, math.min(10, shell_setting("workspaceMax", 5)))

-- the workspace number `step` away from the current one, or nil past 1 / WORKSPACE_MAX
local function workspace_beside(step)
    local ws = hl.get_active_workspace()
    local target = ((ws and ws.id) or 1) + step
    if target >= 1 and target <= WORKSPACE_MAX then
        return target
    end
    return nil
end

-- go_to_workspace(id): go to workspace `id` (SUPER + 1…5, SUPER + Left / Right at the edge);
-- focus_or_workspace(direction, step): SUPER + Left / Right. (In a block: this file is near Lua's
-- limit of 200 local names.)
local go_to_workspace, focus_or_workspace
do
    -- `w` is maximized or fullscreen: Hyprland's own (on a tiled workspace, or an app's own
    -- fullscreen), or as a floating window on a workspace without tiling (SUPER + F / F11 there)
    local function max_or_fullscreen(w)
        local ok, fs = pcall(function() return w.fullscreen end)
        if ok and type(fs) == "number" and fs ~= 0 then
            return true
        end
        return at_max_box(w) or in_float_fs(w)
    end

    -- On workspace `ws_id` without tiling: the window maximized or covering the screen there gets
    -- the focus (of several, the one focused last - the one in front). Focused by a dispatch, it
    -- also comes to the front ("window.active" above).
    local function focus_covering_window(ws_id)
        if not ws_id or not untiled[ws_id] then
            return
        end
        local best, rank
        for _, o in ipairs(hl.get_workspace_windows(ws_id) or {}) do
            pcall(function()
                if o.mapped == true and o.hidden ~= true and max_or_fullscreen(o) then
                    local r = o.focus_history_id        -- 0 = focused last; -1 = never
                    r = (type(r) == "number" and r >= 0) and r or math.huge
                    if not best or r < rank then
                        best, rank = o, r
                    end
                end
            end)
        end
        local id = window_id(best)
        if id and id ~= window_id(hl.get_active_window()) then
            hl.dispatch(hl.dsp.focus({ window = "address:" .. id }))
        end
    end

    -- go to workspace `id` (SUPER + 1…5, SUPER + Left / Right at the edge, a workspace pill in the island:
    -- frameshell_go_workspace below)
    function go_to_workspace(id)
        local ws = hl.get_active_workspace()
        local from = ws and ws.id
        -- With a sticky window (SUPER + Pause) on the screen a workspace with no other window isn't
        -- empty for Hyprland, so going there would leave the focus on the window you left (the
        -- sticky one can't take it, PIP.update_focus). So the sticky one stays behind for that
        -- moment - the workspace is empty, nothing has the focus, as on any empty workspace - and
        -- then comes along, sticky again, before anything is drawn (on its own screen, should the
        -- workspace be on another one).
        local lifted = {}
        if from ~= id and PIP.nothing_on(id) then
            for wid in pairs(PIP.windows) do
                pcall(function()
                    local w = hl.get_window("address:" .. wid)
                    if w and window_id(w) == wid and w.pinned == true then
                        hl.dispatch(hl.dsp.window.pin({ window = w, action = "disable" }))
                        lifted[#lifted + 1] = w
                    end
                end)
            end
        end
        hl.dispatch(hl.dsp.focus({ workspace = id }))
        for _, w in ipairs(lifted) do
            pcall(function()
                local now = hl.get_active_workspace()
                local here = now and now.monitor and now.monitor.name
                if now and now.id == id and (not here or not w.monitor or w.monitor.name == here) then
                    hl.dispatch(hl.dsp.window.move({ window = w, workspace = id, follow = false }))
                end
            end)
            hl.dispatch(hl.dsp.window.pin({ window = w, action = "enable" }))
        end
        ws = hl.get_active_workspace()
        if ws and ws.id == id and from ~= id then
            pcall(focus_covering_window, id)
        end
    end

    -- Sticky windows (SUPER + Pause, PIP) never get the focus from the keys: when Hyprland's pick
    -- that way is one, the nearest other window that way gets it instead - one beside `from` (the
    -- two overlap the other way) first, then the closest; nil if there is none.
    local function nearest_that_way(from, direction)
        local fb, ws, fid = box_of(from), from.workspace, window_id(from)
        if not fb or not ws then
            return nil
        end
        local horiz = direction == "left" or direction == "right"
        local fcx, fcy = fb.x + fb.w / 2, fb.y + fb.h / 2
        local best, best_score
        for _, o in ipairs(hl.get_workspace_windows(ws.id) or {}) do
            pcall(function()
                if window_id(o) == fid or o.mapped ~= true or o.hidden == true or PIP.is(o) then
                    return
                end
                local b = box_of(o)
                if not b then
                    return
                end
                local cx, cy = b.x + b.w / 2, b.y + b.h / 2
                local ahead                                  -- its middle is that way
                if direction == "right" then ahead = cx > fcx
                elseif direction == "left" then ahead = cx < fcx
                elseif direction == "down" then ahead = cy > fcy
                else ahead = cy < fcy end
                if not ahead then
                    return
                end
                local gap, overlap
                if horiz then
                    gap = direction == "right" and b.x - (fb.x + fb.w) or fb.x - (b.x + b.w)
                    overlap = math.min(fb.y + fb.h, b.y + b.h) - math.max(fb.y, b.y)
                else
                    gap = direction == "down" and b.y - (fb.y + fb.h) or fb.y - (b.y + b.h)
                    overlap = math.min(fb.x + fb.w, b.x + b.w) - math.max(fb.x, b.x)
                end
                local score = (overlap > 0 and 0 or 1e6) + math.max(0, gap)
                    + (horiz and math.abs(cy - fcy) or math.abs(cx - fcx)) / 1000
                if not best or score < best_score then
                    best, best_score = o, score
                end
            end)
        end
        return best
    end

    -- SUPER + arrow keys: the focus that way, never onto a sticky window; true if it moved
    function PIP.focus_that_way(direction)
        local from = hl.get_active_window()
        local before = window_id(from)
        hl.dispatch(hl.dsp.focus({ direction = direction }))
        local now = hl.get_active_window()
        local id = window_id(now)
        if not id or id == before then
            return false
        end
        if not PIP.is(now) then
            return true
        end
        local o = from and not PIP.is(from) and nearest_that_way(from, direction)
        if o then
            hl.dispatch(hl.dsp.focus({ window = "address:" .. window_id(o) }))
            return true
        end
        if before then
            hl.dispatch(hl.dsp.focus({ window = "address:" .. before }))   -- nothing that way after all
        end
        return false
    end

    function focus_or_workspace(direction, step)
        local active = hl.get_active_window()
        local before = window_id(active)
        if before and not max_or_fullscreen(active) then
            if PIP.focus_that_way(direction) then
                return                                   -- there was a window that way
            end
        end
        local target = workspace_beside(step)
        if target then
            go_to_workspace(target)
        end
    end
end

-- A workspace you go to (the keys, the island, the app switcher ...) with a sticky window
-- (SUPER + Pause) still focused - sticky windows don't take the focus (no_focus), but one that
-- had it as it went sticky keeps it until it moves: the window focused last there gets it
-- (with none there, nothing has the focus - Hyprland won't give it to a sticky window). A window
-- being carried there (SUPER + SHIFT + Left / Right) is no sticky one (PIP.is).
hl.on("workspace.active", function()
    pcall(hl.timer, function()
        pcall(function()
            local a = hl.get_active_window()
            if not a or not PIP.is(a) then
                return
            end
            local o = PIP.last_used()
            if o and window_id(o) then
                hl.dispatch(hl.dsp.focus({ window = "address:" .. window_id(o) }))
            end
        end)
    end, { timeout = 1, type = "oneshot" })
end)

-- Leaving a workspace with a maximized / fullscreen window: while the workspaces slide,
-- Hyprland draws both of them the way it draws the one you go to - and with no maximized or
-- fullscreen window there, that is every tile in the order they are stacked, the focused one
-- last (render/Renderer.cpp, renderWorkspaceWindows). The maximized / fullscreen window you
-- leave is then just a tile, often an older one, so the tiles under it were drawn over it until
-- the slide was over. So the moment you leave, it goes to the top of the stack (alter_zorder:
-- on its own workspace it is in front anyway, so nothing else changes). Any way of leaving:
-- the keys, the island, the app switcher. (Hyprland's own maximize / fullscreen; on a workspace
-- without tiling the maximized one is in front of the stack already.)
do
    local shown = {}            -- [monitor name] = the workspace it showed last
    pcall(function()
        for _, m in ipairs(hl.get_monitors() or {}) do
            local ws = m.active_workspace
            if m.name and ws then
                shown[m.name] = ws.id
            end
        end
    end)
    hl.on("workspace.active", function(ws)
        pcall(function()
            local m = ws.monitor
            local name = m and m.name
            if not name or ws.special == true then
                return
            end
            local prev = shown[name]
            shown[name] = ws.id
            if prev == ws.id then
                return
            end
            -- (not known yet: every other workspace on that screen)
            for _, o in ipairs(prev and hl.get_workspace_windows(prev) or hl.get_windows() or {}) do
                pcall(function()
                    local on = o.workspace and o.workspace.id
                    local om = o.monitor and o.monitor.name
                    if o.mapped == true and o.hidden ~= true and o.fullscreen ~= 0 and on ~= ws.id
                        and (prev or om == name) then
                        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = o }))
                    end
                end)
            end
        end)
    end)
end

-- The shell calls this for a workspace pill in the island (services/Spaces.qml):
--   hyprctl dispatch 'frameshell_go_workspace(3)'
-- - the same as SUPER + 3 (go_to_workspace: also with a sticky window on the screen).
function frameshell_go_workspace(id)
    return function()
        pcall(go_to_workspace, tonumber(id))
    end
end

-- true when another tiled window of the same workspace sits beside `w` in that direction
local function tile_beside(w, direction)
    local me = box_of(w)
    local ok, ws = pcall(function() return w.workspace end)
    if not me or not ok or not ws then
        return false
    end
    for _, o in ipairs(hl.get_workspace_windows(ws.id) or {}) do
        local b = window_id(o) ~= window_id(w) and not o.floating and box_of(o)
        if b and b.y < me.y + me.h and b.y + b.h > me.y then        -- they overlap vertically
            if direction == "left" and b.x + b.w <= me.x + 1 then
                return true
            elseif direction == "right" and b.x >= me.x + me.w - 1 then
                return true
            end
        end
        if b and b.x < me.x + me.w and b.x + b.w > me.x then        -- they overlap horizontally
            if direction == "up" and b.y + b.h <= me.y + 1 then
                return true
            elseif direction == "down" and b.y >= me.y + me.h - 1 then
                return true
            end
        end
    end
    return false
end

-- Moving a window to another workspace ----------------------------------------------
-- On its own, Hyprland puts the window on the other workspace at once: for a frame or two it
-- is gone from the screen, then it flies back in from the edge with the new workspace (and
-- grows / moves to its new tile on top of that), so it runs ahead of everything else.
-- Here it stays on screen and glides from where it is to where it will be, while the
-- workspaces slide - same curve, same 300 ms, so it arrives together with them.
--
-- Where it lands: on the side it comes from. Moved to a workspace on the right it takes the
-- left-most place there (beside the left-most window, on its left); moved to the left, the
-- right-most place. On an empty workspace it fills the screen as usual.
--
-- How: the window becomes a pinned floating window exactly where it is (pinned windows don't
-- slide with the workspaces, so nothing moves yet), the view goes to the other workspace, the
-- window is tiled there for a moment to learn its place and comes straight back, then glides
-- there. If one window is there already, it makes room at the same time (it floats for that
-- moment, at its own place). The moment the slide is over both are tiled for good, right
-- where they already are, so nothing moves any more. (With two or more windows there, they
-- make room right after the slide: floating them would lose your split sizes.)
-- A floating window keeps its place on the screen, like Hyprland does. A maximized or fullscreen
-- window leaves that first (move_to_workspace), then moves like any other.
-- carrying: window address -> {
--   target, tiled (was it tiled), side ("l" / "r": the side of the other windows it takes),
--   center_y (where it came from), others (tiled windows already there), anchor (address of
--   the one window making room, when there is exactly one), n (latest move), queue }
local carrying = {}
local move_or_workspace                -- (below) SUPER + SHIFT + Left / Right
PIP.carried = function(id) return id ~= nil and carrying[id] ~= nil end

-- A quick SUPER + SHIFT + Left / Right while the window is still on its way that can't be done right
-- away (two or more windows there) waits until it has settled, so it is never lost.
local function run_queue(id, q)
    while #q > 0 do
        local w = hl.get_active_window()
        if not w or window_id(w) ~= id then
            return                     -- you switched to another window meanwhile
        end
        local item = table.remove(q, 1)
        move_or_workspace(item[1], item[2])
        local rec = carrying[id]
        if rec then                    -- it set off to another workspace: the rest waits for that
            for _, it in ipairs(q) do
                table.insert(rec.queue, it)
            end
            return
        end
    end
end

-- Tiles under a maximized / fullscreen window ----------------------------------------
-- While a tiled window is maximized or fullscreen, Hyprland does not lay out the other tiles of
-- its workspace: a window that comes in, leaves or closes there leaves them as they were (a gap,
-- a new one at a spot from before, a third narrow column) until that maximize / fullscreen ends.
-- So for a moment it ends - the tiles are laid out - and it starts again, all in one go, so none
-- of it shows, and the app is not told (only Hyprland's own state changes, not the one the app
-- sees). `fn`, if given, tiles something there meanwhile.
local laying_out = false
-- (declared above, at "Tiling on again": the tiling toggle reads the tiles with it)
function with_tiles_laid_out(ws_id, fn)
    if laying_out or type(ws_id) ~= "number" then
        if fn then
            pcall(fn)
        end
        return
    end
    local held = {}
    for _, o in ipairs(hl.get_workspace_windows(ws_id) or {}) do
        pcall(function()
            if o.mapped == true and not o.floating and type(o.fullscreen) == "number" and o.fullscreen ~= 0 then
                held[#held + 1] = { w = o, internal = o.fullscreen, client = o.fullscreen_client or 0,
                                    from_max = o.fullscreen == 3 or fs_from_max[o.address] == true }
            end
        end)
    end
    if #held == 0 then
        if fn then
            pcall(fn)
        end
        return
    end
    laying_out = true
    for _, h in ipairs(held) do
        pcall(set_fullscreen_state, h.w, 0, h.client)
    end
    if fn then
        pcall(fn)
    end
    for _, h in ipairs(held) do
        pcall(function()
            if h.w.mapped ~= true then
                return
            end
            if h.from_max and h.internal >= 2 then
                set_fullscreen_state(h.w, 1, 1)          -- maximized first: F11 goes back to it
            end
            set_fullscreen_state(h.w, h.internal, h.client)
            resync_fullscreen(h.w)
        end)
    end
    laying_out = false
end

-- after a tiled window came, left or closed: that workspace, if a window there is maximized /
-- fullscreen and there are other tiles, gets them laid out (a moment later, once Hyprland is
-- done; once for several). Only there - not every fullscreen window everywhere (a game).
local relayout_pending = false
local relayout_ids = {}
local relayout_all = false
local function relayout_later(ws_id)                 -- nil: every workspace (where unknown)
    if ws_id == nil then
        relayout_all = true
    elseif type(ws_id) == "number" and ws_id > 0 then
        relayout_ids[ws_id] = true
    else
        return
    end
    if relayout_pending then
        return
    end
    relayout_pending = true
    local queued = pcall(hl.timer, function()
        relayout_pending = false
        local ids, all = relayout_ids, relayout_all
        relayout_ids, relayout_all = {}, false
        local found, tiles = {}, {}
        for _, o in ipairs(hl.get_windows() or {}) do
            pcall(function()
                local ws = o.workspace
                if o.mapped == true and not o.floating and ws and type(ws.id) == "number" and ws.id > 0 then
                    if o.fullscreen ~= 0 then
                        found[ws.id] = true
                    else
                        tiles[ws.id] = true
                    end
                end
            end)
        end
        for id in pairs(found) do
            if tiles[id] and (all or ids[id]) then
                with_tiles_laid_out(id)
            end
        end
    end, { timeout = 1, type = "oneshot" })
    if not queued then
        relayout_pending = false
        relayout_ids, relayout_all = {}, false
    end
end

local seen_on = {}          -- [address] = the workspace a window was last seen on (a move: where from)
hl.on("window.open", function(w)
    pcall(function()
        seen_on[w.address] = w.workspace and w.workspace.id
        if not w.floating then
            relayout_later(w.workspace and w.workspace.id)
        end
    end)
end)
hl.on("window.close", function(w)
    pcall(function()
        local id = w.workspace and w.workspace.id
        seen_on[w.address] = nil
        if not w.floating then
            relayout_later(id)
        end
    end)
end)
hl.on("window.move_to_workspace", function(w, ws)
    pcall(function()
        local from = seen_on[w.address]
        local to = (ws and ws.id) or (w.workspace and w.workspace.id)
        seen_on[w.address] = to
        relayout_later(from)                         -- (nil, not seen yet: every workspace)
        relayout_later(to)
    end)
end)

-- the tiled windows of workspace `ws` (but `skip`), each { win, id, box }
local function tiled_windows(ws, skip)
    local out = {}
    for _, o in ipairs(hl.get_workspace_windows(ws) or {}) do
        pcall(function()
            local oid = window_id(o)
            -- (not one closing - Hyprland still lists it while it fades out - or hidden)
            local b = oid ~= skip and o.mapped == true and o.hidden ~= true and not o.floating and box_of(o)
            if b then
                out[#out + 1] = { win = o, id = oid, box = b }
            end
        end)
    end
    return out
end

-- Moving a tiled window within its workspace (SUPER + SHIFT + arrow keys).
-- Dwindle moves a window by taking it out and putting it in again just past its edge, so:
-- * nothing beside it that way: it stays (dwindle would turn it into a strip along that edge)
-- * when the windows on that side can only be the other half of its split, it swaps places
--   with them as a whole ("swapsplit": the two halves of its split change sides) - e.g. a
--   window on the left beside a column of two, or one at the bottom under a row of two
-- * otherwise dwindle moves it, as before
-- Returns false when there was nothing that way (SUPER + SHIFT + Left / Right then go on to the next
-- workspace).
--
-- The other half of its split (its "partner"): the windows in a rectangle as tall as the window
-- (moving left / right) or as wide (up / down), from the window to the far edge of some window
-- that way, with every other window either completely in it or completely out of it. The real
-- partner is always such a rectangle; when there is exactly one on that side and none on the
-- three others, that one is it. Otherwise it is unclear (two windows above two others look the
-- same split either way), and dwindle moves it.
local OPPOSITE = { left = "right", right = "left", up = "down", down = "up" }
local ACROSS = { left = { "up", "down" }, right = { "up", "down" }, up = { "left", "right" }, down = { "left", "right" } }

-- a box in "move" coordinates: u along the move (growing that way), v across it
local function to_uv(b, direction)
    if direction == "right" then
        return b.x, b.x + b.w, b.y, b.y + b.h
    elseif direction == "left" then
        return -(b.x + b.w), -b.x, b.y, b.y + b.h
    elseif direction == "down" then
        return b.y, b.y + b.h, b.x, b.x + b.w
    end
    return -(b.y + b.h), -b.y, b.x, b.x + b.w                  -- up
end

-- how many such rectangles there are on the `direction` side of box `me` (`others`: the boxes of
-- the other tiled windows there)
local function partners_on(me, others, direction)
    local T = 2
    local u1, u2, v1, v2 = to_uv(me, direction)
    local fars = {}
    for _, b in ipairs(others) do
        local a1, a2, c1, c2 = to_uv(b, direction)
        if a1 >= u2 - T and c1 < v2 - T and c2 > v1 + T then     -- that way, and level with it
            fars[#fars + 1] = a2
        end
    end
    table.sort(fars)
    local count, last = 0, nil
    for _, far in ipairs(fars) do
        if last == nil or far > last + T then
            last = far
            local inside, clean = 0, true
            for _, b in ipairs(others) do
                local a1, a2, c1, c2 = to_uv(b, direction)
                if a1 >= u2 - T and a2 <= far + T and c1 >= v1 - T and c2 <= v2 + T then
                    inside = inside + 1
                elseif not (a2 <= u1 + T or a1 >= far - T or c2 <= v1 + T or c1 >= v2 - T) then
                    clean = false               -- this one sticks out of the rectangle
                    break
                end
            end
            if clean and inside > 0 then
                count = count + 1
            end
        end
    end
    return count
end

local function move_within(w, direction)
    if not tile_beside(w, direction) then
        return false
    end
    local me = box_of(w)
    local ok, ws = pcall(function() return w.workspace.id end)
    local others = {}
    for _, t in ipairs(ok and tiled_windows(ws, window_id(w)) or {}) do
        others[#others + 1] = t.box
    end
    local swap = me ~= nil and partners_on(me, others, direction) == 1
        and partners_on(me, others, OPPOSITE[direction]) == 0
        and partners_on(me, others, ACROSS[direction][1]) == 0
        and partners_on(me, others, ACROSS[direction][2]) == 0
    -- also always clear: a window as tall as all the windows (left / right) - or as wide (up /
    -- down) - at the edge it moves away from (its partner can only be on the side it moves to,
    -- e.g. the left one of three columns)
    if me and not swap and #others > 0 then
        local T = 2
        local e = { l = me.x, t = me.y, r = me.x + me.w, b = me.y + me.h }
        for _, b in ipairs(others) do
            e.l, e.t = math.min(e.l, b.x), math.min(e.t, b.y)
            e.r, e.b = math.max(e.r, b.x + b.w), math.max(e.b, b.y + b.h)
        end
        local tall = me.y <= e.t + T and me.y + me.h >= e.b - T
        local wide = me.x <= e.l + T and me.x + me.w >= e.r - T
        swap = (direction == "right" and tall and me.x <= e.l + T)
            or (direction == "left" and tall and me.x + me.w >= e.r - T)
            or (direction == "down" and wide and me.y <= e.t + T)
            or (direction == "up" and wide and me.y + me.h >= e.b - T)
    end
    blur_live_while_moving()
    if swap then
        hl.dispatch(hl.dsp.layout("swapsplit"))
    else
        hl.dispatch(hl.dsp.window.move({ direction = direction }))
    end
    return true
end

-- the move keys: a tiled window as above; a floating one goes to that edge of the screen
local function move_key(direction)
    return function()
        local w = hl.get_active_window()
        if not w then
            return
        end
        local ok, floating = pcall(function() return w.floating end)
        if ok and floating then
            hl.dispatch(hl.dsp.window.move({ direction = direction }))
        else
            pcall(move_within, w, direction)
        end
    end
end

-- the tiled window on workspace `ws` at the edge facing where the moved window comes from:
-- the left-most one when `side` is "l", the right-most when "r" (nil: no tiled windows)
local function edge_window(ws, side, skip, center_y)
    local best, best_edge, best_dy
    for _, t in ipairs(tiled_windows(ws, skip)) do
        local b = t.box
        local edge = side == "l" and b.x or -(b.x + b.w)
        local dy = math.abs(b.y + b.h / 2 - center_y)
        if best == nil or edge < best_edge - 1 or (math.abs(edge - best_edge) <= 1 and dy < best_dy) then
            best, best_edge, best_dy = b, edge, dy
        end
    end
    return best
end

-- put a floating window exactly on box `b` (resize first: it resizes around its centre)
local function place(w, b)
    hl.dispatch(hl.dsp.window.resize({ window = w, x = b.w, y = b.h }))
    hl.dispatch(hl.dsp.window.move({ window = w, x = b.x, y = b.y }))
end

-- Tile `w` into the active workspace on the given side of its edge window - or, with `split`
-- "d", under it (the edge window keeps the top half). Dwindle splits the tile under the mouse
-- pointer, so the pointer is put on that window for this moment (and then back where it was:
-- you don't see it move), and "preselect" picks the side.
--
-- Dwindle splits the window that has the focus when that one is tiled (use_active_for_splits),
-- and the side picked with "preselect" belongs to the workspace on screen until a window is
-- tiled there - so the window is made sure to be on that workspace and to have the focus itself
-- (floating) first. Then where it went is checked: anywhere else (something Hyprland still had
-- in mind), it is done once more.
local function landed(b, a, dir)
    if not b or not a then
        return true
    end
    local function eq(x, y)
        return math.abs(x - y) <= 3
    end
    if dir == "d" then
        return eq(b.x, a.x) and eq(b.x + b.w, a.x + a.w) and eq(b.y + b.h, a.y + a.h) and b.y > a.y + a.h / 4
    elseif dir == "l" then
        return eq(b.x, a.x) and eq(b.y, a.y) and eq(b.y + b.h, a.y + a.h) and b.x + b.w < a.x + a.w * 3 / 4
    else
        return eq(b.x + b.w, a.x + a.w) and eq(b.y, a.y) and eq(b.y + b.h, a.y + a.h) and b.x > a.x + a.w / 4
    end
end

local function tile_at_side(w, id, side, center_y, split)      -- w: window object or "address:0x…"
    local ws = hl.get_active_workspace()
    local win = type(w) == "string" and hl.get_window(w) or w
    pcall(function()
        if ws and win and win.workspace and win.workspace.id ~= ws.id then
            hl.dispatch(hl.dsp.window.move({ window = w, workspace = ws.id, follow = false }))
        end
    end)
    -- (a maximized / fullscreen window there: the tiles laid out meanwhile, so the window at the
    -- edge is read where it really is, and the new one goes in beside it)
    with_tiles_laid_out(ws and ws.id, function()
        local anchor = ws and edge_window(ws.id, side, id, center_y)
        local dir = split or side
        local function tile()
            local cursor = anchor and hl.get_cursor_pos()
            if anchor then
                hl.dispatch(hl.dsp.focus({ window = w }))
                hl.dispatch(hl.dsp.cursor.move({ x = anchor.x + anchor.w / 2, y = anchor.y + anchor.h / 2 }))
                hl.dispatch(hl.dsp.layout("preselect " .. dir))
            end
            set_floating(w, false)
            if cursor then
                hl.dispatch(hl.dsp.cursor.move({ x = cursor.x, y = cursor.y }))
            end
        end
        tile()
        local ok, right = pcall(function()
            return landed(box_of(type(w) == "string" and hl.get_window(w) or w), anchor, dir)
        end)
        if anchor and ok and not right then
            set_floating(w, true)
            tile()
        end
    end)
end

-- 5. settle in the moment the slide (or the last glide) is over: unpin it and tile it for
-- good - right where it already is - then any quick presses that had to wait
local carry_count = 0
local function schedule_settle(id, rec)
    carry_count = carry_count + 1
    local n = carry_count
    rec.n = n
    hl.timer(function()
        local r = carrying[id]
        if not r or r.n ~= n then
            return                     -- moved again meanwhile: that move settles it
        end
        carrying[id] = nil
        local sel = "address:" .. id
        local target = r.target
        pcall(function()
            hl.dispatch(hl.dsp.window.pin({ window = sel, action = "disable" }))
            if r.anchor then
                pcall(set_floating, "address:" .. r.anchor, false)   -- first: it is the one split
            end
            local ws = hl.get_active_workspace()
            if ws and ws.id ~= target then
                -- you went on to yet another workspace during the slide: it stays where it was sent
                hl.dispatch(hl.dsp.window.move({ window = sel, workspace = target, follow = false }))
                if r.tiled and not untiled[target] then
                    hl.dispatch(hl.dsp.window.float({ window = sel, action = "disable" }))
                end
            else
                if r.tiled and not untiled[target] then
                    -- (two windows there side by side: under the one on its side - counted now,
                    -- as they are)
                    local split = #tiled_windows(target, id) == 2 and "d" or nil
                    tile_at_side(sel, id, r.side, r.center_y, split)
                end
                run_queue(id, r.queue)
            end
        end)
    end, { timeout = SLIDE_SPEED * 100 + 10, type = "oneshot" })
end

-- SUPER + SHIFT + Left / Right while it is still on its way, with one window there: to its other side,
-- at once (it glides on from where it is, the other window with it)
local function swap_sides(w, id, rec)
    local side = rec.side == "l" and "r" or "l"
    pcall(function()
        hl.dispatch(hl.dsp.window.pin({ window = w, action = "disable" }))
        if rec.anchor then
            pcall(set_floating, "address:" .. rec.anchor, false)
        end
        tile_at_side(w, id, side, rec.center_y)
        local new = box_of(w)
        local a = rec.anchor and hl.get_window("address:" .. rec.anchor)
        local room = a and box_of(a)
        set_floating(w, true)
        hl.dispatch(hl.dsp.window.pin({ window = w, action = "enable" }))
        if new then
            place(w, new)
        end
        if room then
            set_floating(a, true)
            place(a, room)
        end
        rec.side = side
    end)
    schedule_settle(id, rec)
end

local function move_to_workspace(w, target)
    if not w or not target then
        return
    end
    local id = window_id(w)
    local ok, current, fullscreen, floating = pcall(function()
        return w.workspace and w.workspace.id, w.fullscreen, w.floating
    end)
    if not ok or current == target then
        return
    end
    -- a sticky window (SUPER + Pause) is on every workspace: it stays sticky, the view goes there
    -- (a move would unpin it and leave it on that workspace)
    if id and not carrying[id] and PIP.is(w) then
        hl.dispatch(hl.dsp.focus({ workspace = target }))
        return
    end
    local rec = carrying[id or ""]
    -- maximized / fullscreen: out of it first, then it moves like any other window - glides into its
    -- tile there, or floats in the middle / keeps its place on the screen (workspace without tiling)
    if id and rec == nil then
        pcall(function()
            if fullscreen ~= 0 then
                set_fullscreen_state(w, 0, 0)
                if w.fullscreen_client ~= 0 then
                    set_fullscreen_state(w, 0, 0)    -- (maximized before F11: Hyprland keeps the app told "maximized" once)
                end
            elseif untiled[current] == true and in_float_fs(w) then
                float_unfullscreen(w)               -- covering the screen (F11 with tiling off here)
            elseif untiled[current] == true and at_max_box(w) then
                float_unmaximize(w)                 -- maximized (SUPER + F with tiling off here)
            end
        end)
        local ok2, fs2, fl2 = pcall(function() return w.fullscreen, w.floating end)
        if ok2 then
            fullscreen, floating = fs2, fl2
        end
    end
    -- a window maximized or fullscreen (F11) where it goes: out of it too, so the window comes in
    -- beside it (tiled there, or floating with tiling off there) instead of under it - Hyprland's
    -- own (a tiled workspace, or an app's own fullscreen), or the floating one with tiling off
    -- there (F11 after SUPER + F: out of both)
    if id then
        for _, o in ipairs(hl.get_workspace_windows(target) or {}) do
            pcall(function()
                if window_id(o) == id or o.mapped ~= true then
                    return
                end
                if o.fullscreen ~= 0 then
                    set_fullscreen_state(o, 0, 0)
                    if o.fullscreen_client ~= 0 then
                        set_fullscreen_state(o, 0, 0)
                    end
                elseif untiled[target] == true and in_float_fs(o) then
                    float_unfullscreen(o)
                    if at_max_box(o) then
                        float_unmaximize(o)
                    end
                elseif untiled[target] == true and at_max_box(o) then
                    float_unmaximize(o)
                end
            end)
        end
    end
    local old = box_of(w)
    if not id or not old or (fullscreen ~= 0 and rec == nil) then
        hl.dispatch(hl.dsp.window.move({ window = w, workspace = target }))
        return
    end
    -- tiled there if it was tiled here - or floats here only because tiling is off here
    local tiled = (rec and rec.tiled) or (rec == nil and (not floating or untiled[current] == true))
    -- into a workspace without tiling, a window that was tiled floats in the middle (untiled_box) -
    -- also one that was only on its way through a tiled workspace (moved on before it settled
    -- there: it is the size of its tile there, not of where it came from)
    local was_tiled = (rec and (rec.was_tiled or (rec.tiled and not untiled[current])))
        or (rec == nil and not floating)
    local side = target > current and "l" or "r"      -- the side it comes in from
    local center_y = old.y + old.h / 2

    -- into a workspace without tiling where a window still covers the screen (F11 there - should
    -- it not have come out of it above): it goes under that one. Carried, it would come in over it (a pinned window is drawn over every other), so
    -- it is put there at once, where it goes (floating in the middle if it was tiled, else where
    -- it is on the screen), under it, and the view goes there - it comes in with the workspace.
    if untiled[target] == true then
        local cover
        for _, o in ipairs(hl.get_workspace_windows(target) or {}) do
            if not cover and window_id(o) ~= id and covering(o) then
                cover = o
            end
        end
        if cover then
            if rec then
                carrying[id] = nil                  -- (its settling, still to come, then does nothing)
            end
            pcall(function()
                if rec then
                    hl.dispatch(hl.dsp.window.pin({ window = w, action = "disable" }))
                    if rec.anchor then
                        pcall(set_floating, "address:" .. rec.anchor, false)
                    end
                end
                set_floating(w, true)
                place(w, was_tiled and untiled_box(hl.get_active_monitor()) or old)
                hl.dispatch(hl.dsp.window.move({ window = w, workspace = target, follow = false }))
                hl.dispatch(hl.dsp.focus({ workspace = target }))
                hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = cover }))
            end)
            return
        end
    end

    -- settling in (5.) is scheduled first, so the windows are always unpinned and tiled again,
    -- even if a step below fails
    local me = { target = target, tiled = tiled, was_tiled = was_tiled, side = side, center_y = center_y,
                 others = 0, queue = rec and rec.queue or {} }
    carrying[id] = me
    schedule_settle(id, me)

    pcall(function()
        -- 1. pinned floating window, exactly where it is
        if rec == nil then
            set_floating(w, true)
            place(w, old)
            hl.dispatch(hl.dsp.window.pin({ window = w, action = "enable" }))
            local okp, pinned = pcall(function() return w.pinned end)
            if okp and pinned == false then
                -- Hyprland would not pin it (it still counts it as fullscreen): the plain way
                carrying[id] = nil
                if not floating then
                    set_floating(w, false)
                end
                hl.dispatch(hl.dsp.window.move({ window = w, workspace = target }))
                return
            end
        elseif rec.anchor then
            -- moved on before it settled: the window that was making room tiles back
            pcall(set_floating, "address:" .. rec.anchor, false)
        end

        -- 2. the view goes to the other workspace (the pinned window comes along)
        hl.dispatch(hl.dsp.focus({ workspace = target }))

        -- 3. its place there: tile it for a moment, read the place, back to where it is on screen
        local new = old
        if tiled and not untiled[target] then
            hl.dispatch(hl.dsp.window.pin({ window = w, action = "disable" }))
            local others = tiled_windows(target, id)
            me.others = #others
            -- two windows there (side by side): it goes under the one at the edge it comes in
            -- from - the right one moving left, the left one moving right - instead of a third
            -- narrow column beside them
            me.split = #others == 2 and "d" or nil
            -- (the one window there maximized / fullscreen: it does not make room - it covers it)
            local one_full = #others == 1 and others[1].win.fullscreen ~= 0
            local room
            -- (a maximized / fullscreen window there: its tiles laid out for this, also once it
            -- floats again - see with_tiles_laid_out)
            with_tiles_laid_out(target, function()
                tile_at_side(w, id, side, center_y, me.split)
                new = box_of(w) or old
                room = #others == 1 and not one_full and box_of(others[1].win)   -- where the one window there goes
                set_floating(w, true)
            end)
            place(w, old)
            hl.dispatch(hl.dsp.window.pin({ window = w, action = "enable" }))
            if room then
                -- it makes room during the slide: floating for that moment, from its own place
                local a = others[1]
                set_floating(a.win, true)
                place(a.win, a.box)
                place(a.win, room)
                me.anchor = a.id
            end
        elseif was_tiled and untiled[target] then
            -- tiling is off there: it floats, the size of one tile of four, in the middle
            new = untiled_box(hl.get_active_monitor()) or old
        end

        -- 4. glide there during the slide
        place(w, new)
        hl.dispatch(hl.dsp.focus({ window = w }))
    end)

end

-- Minimize: Hyprland has no minimized state, so the window goes to a hidden workspace
-- ("special:minimized"). Click it in the bottom bar or in the island, or pick it with
-- SUPER + Space, and it comes back to the workspace you are on (frameshell_restore below).
-- Remembered for that: whether it is a window that tiles - tiled, or floating only because
-- tiling is off on its workspace - or one that floats on its own (floats_on_own: a dialog), and
-- whether tiling was off on its workspace (for a maximized / fullscreen one) and whether it was
-- maximized there (as a floating window: "Maximize on a workspace without tiling").
-- It only fades out, where it is. On its own Hyprland would slide a tiled window to its tile in
-- the hidden workspace (to the left or right) while it fades, so a tiled window floats there
-- instead, in its own place and size (it gets its tile back when it comes back). A floating or
-- maximized one stays where it is anyway; one covering the screen (F11, tiling off) is put back
-- over the screen for its fade.
local minimized = {}                   -- address -> { tiles = true / false, untiled = true / false, max = true / false }

local function minimize()
    local w = hl.get_active_window()
    if w and PIP.is(w) then
        pcall(PIP.off, w)                       -- sticky (SUPER + Pause): back first - Hyprland won't hide a pinned window
    end
    if w then
        local box, from_fs                      -- where it fades out
        pcall(function()
            if w.fullscreen == 0 then
                from_fs = w.floating and in_float_fs(w)
                if not w.floating or from_fs then
                    box = box_of(w)
                end
            end
        end)
        if in_float_fs(w) then
            pcall(float_unfullscreen, w)        -- covering the screen (F11, tiling off): it comes back without
        end
        local rec
        pcall(function()
            local ws = w.workspace
            local id = window_id(w)
            local off = ws ~= nil and untiled[ws.id] == true
            rec = { tiles = not floats_on_own[id] and (not w.floating or off), untiled = off,
                    max = off and at_max_box(w) }
            minimized[id] = rec
        end)
        hl.dispatch(hl.dsp.window.move({ window = w, workspace = "special:minimized", follow = false }))
        -- (a dialog covering the screen keeps its own place: it comes back where it is in the hidden workspace)
        if box and not (from_fs and not (rec and rec.tiles)) then
            pcall(function()
                if not (w.workspace and w.workspace.name == "special:minimized") then
                    return                      -- it did not go (a pinned window)
                end
                if not w.floating then
                    set_floating(w, true)
                end
                if w.floating then
                    place(w, box)
                end
            end)
        end
    end
end

hl.on("window.close", function(w)
    pcall(function()
        minimized[window_id(w)] = nil
        floats_on_own[window_id(w)] = nil
        float_max[window_id(w)] = nil
    end)
end)

-- Bringing back a minimized window ----------------------------------------------------
-- The shell calls this when you pick a minimized window (app switcher, bottom bar, island):
--   hyprctl dispatch 'frameshell_restore("0x…")'
-- It comes back the way an app opens: on the workspace you are on, on the right like a new
-- window, fading in and growing from 88 % to its full size from the middle (like "windowsIn":
-- popin 88 %, same curve and time) while the other windows make room. On its own Hyprland
-- would slide it over from where it was hidden (the whole screen), so it seemed to open on
-- the left and then move to the right.
-- Like a new window it fits the workspace it comes back to: a window that tiles is tiled
-- there - also one that floated because tiling was off where it was minimized - or, with
-- tiling off there, floats the size of one tile of four in the middle (untiled_box). A window
-- that floats on its own keeps its size. A maximized / fullscreen one stays so on a workspace
-- like the one it was minimized on (tiling on, or off); on the other kind it fits in the same
-- way (out of maximize / fullscreen first).
-- How: the window is made invisible with its animations off, put in its place and shrunk to
-- 88 % (it jumps there unseen); a moment later its animations are back on and it grows and
-- fades in.
local POPIN = 0.88
local restore_count = 0

-- see-through or not, whether it has the focus or not: the prop "opacity" alone only counts
-- while the window has the focus - a window not focused yet (the one coming back) uses
-- "opacity_inactive", a fullscreen one "opacity_fullscreen" - so all three are set
local function set_window_opacity(sel, value)
    for _, prop in ipairs({ "opacity", "opacity_inactive", "opacity_fullscreen" }) do
        pcall(hl.dispatch, hl.dsp.window.set_prop({ window = sel, prop = prop, value = value }))
    end
end

function frameshell_restore(address)
    return function()
        local sel = "address:" .. address
        local w = hl.get_window(sel)
        local ws = hl.get_active_workspace()
        if not w or not ws then
            return
        end
        local ok, current = pcall(function() return w.workspace and w.workspace.id end)
        if ok and current == ws.id then
            hl.dispatch(hl.dsp.focus({ window = sel }))   -- it is here already
            return
        end
        restore_count = restore_count + 1
        local n = restore_count
        local box, tiled

        -- 2. (scheduled first, so the window never stays invisible) grow and fade in
        hl.timer(function()
            pcall(hl.dispatch, hl.dsp.window.set_prop({ window = sel, prop = "no_anim", value = "unset" }))
            set_window_opacity(sel, "1")
            pcall(function()
                if box then
                    -- the curve new windows open with, for this one movement
                    hl.animation({ leaf = "windowsMove", enabled = true, speed = SLIDE_SPEED, bezier = "emphasizedDecel" })
                    if tiled then
                        blur_live_while_moving()   -- the others make room, as for a new window
                        set_floating(sel, false)
                    else
                        place(sel, box)
                    end
                    hl.timer(function()
                        if restore_count == n then
                            hl.animation({ leaf = "windowsMove", enabled = true, speed = SLIDE_SPEED, bezier = MOVE_CURVE })
                        end
                    end, { timeout = SLIDE_SPEED * 100 + 40, type = "oneshot" })
                end
                hl.dispatch(hl.dsp.focus({ window = sel }))
            end)
        end, { timeout = 30, type = "oneshot" })

        -- 1. unseen: onto this workspace, read its place, shrink to 88 % in the middle of it
        pcall(function()
            -- does it tile? (not remembered - minimized before Hyprland reloaded this file: yes,
            -- unless it is known to float on its own)
            local key = window_id(w)
            local rec = minimized[key]
            minimized[key] = nil
            local tiles = not floats_on_own[key]
            if rec then
                tiles = rec.tiles
            end
            hl.dispatch(hl.dsp.window.set_prop({ window = sel, prop = "no_anim", value = "1" }))
            set_window_opacity(sel, "0")
            hl.dispatch(hl.dsp.window.move({ window = sel, workspace = ws.id, follow = false }))
            local here = hl.get_window(sel)
            if here and here.fullscreen ~= 0 and rec and rec.untiled ~= (untiled[ws.id] == true) then
                set_fullscreen_state(sel, 0, 0)    -- the other kind of workspace: out of maximize / fullscreen
                here = hl.get_window(sel)
            end
            local b
            if here and here.fullscreen == 0 then
                tiled = tiles and not untiled[ws.id]
                if tiled then
                    set_floating(sel, false)       -- its tile here (one that floated is tiled now)
                    b = box_of(hl.get_window(sel) or here)
                elseif tiles then
                    -- tiling off here: like a new window - or maximized again, if it was maximized
                    -- on a workspace without tiling
                    local m = hl.get_active_monitor()
                    b = (rec and rec.max and rec.untiled and max_box(m)) or untiled_box(m)
                end
                b = b or box_of(here)
            end
            if b then
                set_floating(sel, true)
                place(sel, {
                    x = b.x + b.w * (1 - POPIN) / 2, y = b.y + b.h * (1 - POPIN) / 2,
                    w = b.w * POPIN, h = b.h * POPIN,
                })
                box = b
            end
        end)
    end
end

-- The shell calls this to bring a window to the front (the dock, the island, the app switcher):
--   hyprctl dispatch 'frameshell_activate("0x…")'
-- A minimized one comes back (frameshell_restore), any other is focused. Hyprland itself decides
-- which, not the shell: the shell's picture of where a window is can be a moment late, and
-- focusing a window that is still in the hidden workspace would show that workspace.
function frameshell_activate(address)
    return function()
        local sel = "address:" .. address
        local w = hl.get_window(sel)
        if not w then
            return
        end
        local ok, name = pcall(function() return w.workspace and w.workspace.name end)
        if ok and name == "special:minimized" then
            frameshell_restore(address)()
        else
            hl.dispatch(hl.dsp.focus({ window = sel }))
        end
    end
end

-- The hidden workspace of the minimized windows is never shown. Hyprland shows a special
-- workspace over the one you are on when a window in it is focused - an app asking for its
-- window, like an editor you minimized when you open a file with it - and new windows would
-- then open in it: a layer of tiles over your windows. So it is closed again, and the window
-- that was asked for comes back, as from the bottom bar (frameshell_restore).
-- Closing it: HLMonitor:set_special_workspace(nil). (With no argument at all Hyprland reports an
-- error; Hyprland 0.56.2 itself wanted { workspace = nil } and stops at a nil - so that is tried
-- when the first did not close it.)
hl.on("workspace.special_active", function(ws, mon)
    local ok, name = pcall(function() return ws and ws.name end)
    if ok and name == "special:minimized" and mon then
        hl.timer(function()
            local function shown()
                local ok2, s = pcall(function() return mon.active_special_workspace end)
                return ok2 and s ~= nil and s.name == "special:minimized"
            end
            if not shown() then
                return
            end
            -- the window that was asked for: the one focused in there
            local asked
            pcall(function()
                local w = hl.get_active_window()
                if w and w.workspace and w.workspace.name == "special:minimized" then
                    asked = window_id(w)
                end
            end)
            pcall(function() mon:set_special_workspace(nil) end)
            if shown() then
                pcall(function() mon:set_special_workspace({}) end)
            end
            if asked then
                pcall(function() frameshell_restore(asked)() end)
            end
        end, { timeout = 1, type = "oneshot" })
    end
end)

move_or_workspace = function(direction, step)
    local w = hl.get_active_window()
    if not w then
        return
    end
    local id = window_id(w)
    local rec = carrying[id or ""]
    if rec then
        -- still on its way (pressed again quickly): do the step right away where possible
        if rec.tiled and not untiled[rec.target] and rec.others <= 1 then
            if rec.others == 1 and (direction == "right") == (rec.side == "l") then
                swap_sides(w, id, rec)          -- the other window is that way: to its other side
            else
                local target = workspace_beside(step)   -- nothing that way: on to the next workspace
                if target then
                    move_to_workspace(w, target)
                end
            end
        else
            table.insert(rec.queue, { direction, step })   -- right after it settles
        end
        return
    end
    local carry
    if w.fullscreen ~= 0 then
        carry = true                                 -- fullscreen / maximized: nothing beside it
    elseif w.floating then
        carry = true                                 -- floating: straight to the workspace beside
    else
        carry = not move_within(w, direction)        -- nothing beside it that way: on to the next workspace
    end
    local target = carry and workspace_beside(step)
    if target then
        move_to_workspace(w, target)
    end
end


-- ── Hyprland's default keybinds ─────────────────────────────────────────────
-- The same keys as Hyprland's own example config (example/hyprland.lua), wired to the
-- shell's apps and features where it has its own (launcher, log out confirmation).

bind(mod .. " + Q", hl.dsp.exec_cmd(terminal),              { description = "Open a terminal" })
bind(mod .. " + C", hl.dsp.window.close(),                   { description = "Close window" })
bind(mod .. " + M", hl.dsp.exec_cmd(logout),                 { description = "Log out" })
bind(mod .. " + E", hl.dsp.exec_cmd(homeFolder),             { description = "Open the file manager" })
bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }), { description = "Toggle floating window" })
bind(mod .. " + R", launcher_toggle,                         { description = "Open the launcher" })
bind(mod .. " + P", hl.dsp.window.pseudo(),                  { description = "Pseudotile window" })
bind(mod .. " + J", hl.dsp.layout("togglesplit"),            { description = "Toggle window split" })   -- dwindle only

-- Move focus with SUPER + arrow keys. Left / Right go on to the workspace beside it when there
-- is no window that way (the edge of the screen, or an empty workspace).
bind(mod .. " + left",  function() focus_or_workspace("left", -1) end, { description = "Focus window left, at the edge (or on a maximized / fullscreen one): workspace to the left" })
bind(mod .. " + right", function() focus_or_workspace("right", 1) end, { description = "Focus window right, at the edge (or on a maximized / fullscreen one): workspace to the right" })
bind(mod .. " + up",    function() PIP.focus_that_way("up") end,       { description = "Focus window up" })
bind(mod .. " + down",  function() PIP.focus_that_way("down") end,     { description = "Focus window down" })

-- SUPER + 1…5 switches workspace (to the window maximized or covering the screen there, on a
-- workspace without tiling: go_to_workspace), SUPER + SHIFT + 1…5 moves the window there (and
-- follows it). Only up to the last workspace (WORKSPACE_MAX = workspaceMax in Config.qml, 5;
-- 10 with the shell's "10 workspaces"); with 10, workspace 10 is on the 0 key.
-- "10 workspaces" switched on while Hyprland runs (the shell calls frameshell_workspaces): the
-- keys up to 0 are bound then; switched off, the ones past workspaceMax are switched off again
-- (and do nothing, should Hyprland not switch binds off). Until it is first switched on they
-- are not bound at all, so they stay free for apps.
do
    local number_binds = {}             -- workspace -> its two binds (SUPER + key, SUPER + SHIFT + key)

    local function bind_number(i)
        if number_binds[i] then
            return
        end
        local key = i % 10
        number_binds[i] = {
            bind(mod .. " + " .. key, function()
                if i <= WORKSPACE_MAX then
                    go_to_workspace(i)
                end
            end, { description = "Switch to workspace " .. i }),
            bind(mod .. " + SHIFT + " .. key, function()
                if i <= WORKSPACE_MAX then
                    move_to_workspace(hl.get_active_window(), i)
                end
            end, { description = "Move window to workspace " .. i }),
        }
    end

    for i = 1, WORKSPACE_MAX do
        bind_number(i)
    end

    -- "10 workspaces" on (true) or off (false): SUPER + Left / Right and the number keys go up
    -- to workspace 10, or stop at workspaceMax again (modules/HyprSync.qml of the shell)
    function frameshell_workspaces(ten)
        WORKSPACE_MAX = ten == true and 10 or math.max(1, math.min(10, shell_setting("workspaceMax", 5)))
        for i = 1, 10 do
            if i <= WORKSPACE_MAX then
                pcall(bind_number, i)
            end
            for _, b in ipairs(number_binds[i] or {}) do
                pcall(function() b:set_enabled(i <= WORKSPACE_MAX) end)
            end
        end
    end
end

-- The special workspace (scratchpad)
bind(mod .. " + S",         hl.dsp.workspace.toggle_special("magic"),             { description = "Show / hide the scratchpad" })
bind(mod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }),  { description = "Move window to the scratchpad" })

-- Scroll through existing workspaces with SUPER + mouse wheel
bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Next workspace (scroll)" })
bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { description = "Prev workspace (scroll)" })


-- ── Frameshell's extras (on keys Hyprland's defaults leave free) ─────────────
bind(mod .. " + space",     switcher_next,                  { description = "Switch between open windows" })
-- (while speech to text listens or works it out - SUPER still held from SUPER + Backspace -
-- SUPER + Escape cancels that instead: frameshell_speech_cancel below)
bind(mod .. " + Escape", function()
    if frameshell_speech_cancel and frameshell_speech_cancel() then
        return
    end
    hl.dispatch(hl.dsp.exec_cmd(lockscreen))
end, { description = "Lock the screen" })
bind(mod .. " + B",         hl.dsp.exec_cmd(browser),       { description = "Open a web browser" })
bind(mod .. " + N",         hl.dsp.exec_cmd(textEditor),    { description = "Open the text editor" })
bind(mod .. " + F",         maximize_key,                   { description = "Maximize window" })
bind("F11",                 fullscreen_key,                 { description = "Fullscreen window" })
bind(mod .. " + H",         minimize,                       { description = "Minimize window" })
-- picture in picture: a small window in the top-right corner, on every workspace and over a
-- fullscreen window (a video while you work); again: back (PIP above)
bind(mod .. " + Pause",         PIP.key,                    { description = "Picture in picture (small, on top); with nothing focused: the last one back" })
bind(mod .. " + SHIFT + Pause", PIP.key_back,               { description = "Picture in picture: the last one back" })
bind(mod .. " + Z", function()
    blur_live_while_moving()
    hl.dispatch(hl.dsp.window.swap({ next = true }))
end, { description = "Swap window" })

-- letting go of SUPER finishes SUPER + Space, and lets speech to text type what you said
-- (SUPER + Backspace, frameshell_speech below). `transparent` is required: without it the
-- SUPER + Space bind "shadows" the release bind.
bind_keys({ "SUPER + SUPER_L", "SUPER + SUPER_R" }, function()
    switcher_release()
    if frameshell_speech then
        frameshell_speech("release")()
    end
end, { release = true, transparent = true, non_consuming = true, ignore_mods = true })

-- Move windows: SUPER + SHIFT + arrow keys. Left / Right carry the window on to the workspace
-- beside it when it is already at the edge. Up / Down: not on a workspace without tiling - its
-- windows float there.
local function move_vertical(direction)
    local move = move_key(direction)
    return function()
        local ws = hl.get_active_workspace()
        if ws and untiled[ws.id] then
            return
        end
        move()
    end
end
bind(mod .. " + SHIFT + left",  function() move_or_workspace("left", -1) end, { description = "Move window left, at the edge: to the workspace to the left" })
bind(mod .. " + SHIFT + right", function() move_or_workspace("right", 1) end, { description = "Move window right, at the edge: to the workspace to the right" })
bind(mod .. " + SHIFT + up",    move_vertical("up"),   { description = "Move window up" })
bind(mod .. " + SHIFT + down",  move_vertical("down"), { description = "Move window down" })

-- Screens (more than one monitor)
bind(mod .. " + ALT + left",  hl.dsp.focus({ monitor = "l" }), { description = "Switch to output left" })
bind(mod .. " + ALT + right", hl.dsp.focus({ monitor = "r" }), { description = "Switch to output right" })
bind(mod .. " + ALT + up",    hl.dsp.focus({ monitor = "u" }), { description = "Switch to output up" })
bind(mod .. " + ALT + down",  hl.dsp.focus({ monitor = "d" }), { description = "Switch to output down" })

-- Window tiling on / off for the whole workspace (Next = Page Down)
bind(mod .. " + Next", toggle_tiling_key, { description = "Toggle window tiling" })

bind(mod .. " + comma",     hl.dsp.exec_cmd(qs .. " ipc call ui calendar"),   { description = "Calendar" })
-- the emoji picker: type to search, Enter or a click puts the emoji into the text field you were
-- in (and copies it)
bind(mod .. " + period",    emoji_toggle,                                     { description = "Emoji picker" })
-- the AI chat: opens and closes it; while the AI works in Control mode it stops that, at once - so
-- nothing may keep this key waiting (launcher_immediate)
launcher_immediate[frameshell_ai_key] = "ai"
bind(mod .. " + A",         frameshell_ai_key,                                { description = "AI chat (while the AI controls the screen: stop it)" })
-- (the on-screen keyboard has no key: it is opened on the lock / login screen, their power menu)

-- Speech to text: hold SUPER + Backspace and talk; let go and what you said is typed into the
-- focused window (the shell's services/Speech.qml: OpenAI's Whisper, run on this computer by
-- whisper.cpp). The keys only tell the shell, on Hyprland's event socket:
--   "custom>>frameshell-speech start <screen> <x> <y> <w> <h>"  down, with the focused window
--                                                              (just "<screen>" with none)
--   "... stop"      Backspace up: it stops listening and works out the text
--   "... release"   SUPER up (the release bind above): only now is it typed, so the text can't
--                   set off a SUPER shortcut
--   "... window <screen> <x> <y> <w> <h>"   the focus moved while you talk: the window that stays
--                   bright follows it
--   "... cancel"    Esc while it listens or works the text out: nothing is typed
-- A window counts only when you can see it: mapped, not hidden, on the workspace its screen
-- shows (or that screen's open special workspace, or sticky) - not a minimized one waiting in
-- special:minimized, nor one on another workspace that Hyprland still calls the active one.
-- Otherwise the whole screen goes darker and the text goes to the clipboard. " full" after the
-- window: it covers the whole screen (the island is hidden; the shell shows a capsule instead).
-- With "Disable speech to text" (the Settings app) the shell ignores them.
-- qs -c frame ipc call speech toggle  does the same without holding keys (frameshell_speech).
-- (One table, S: this file is near Lua's limit of 200 local names.)
do
    local S = {
        held = false,           -- SUPER + Backspace went down, SUPER is not up yet
        talking = false,        -- ... and Backspace is not up yet either
        busy = false,           -- the shell listens or works the text out: Esc cancels it
        esc = nil,              -- the Esc bind (on only while busy)
    }

    function S.send(what)
        hl.dispatch(hl.dsp.event("frameshell-speech " .. what))
    end

    -- can you see window `w` on monitor `m`?
    function S.on_screen(w, m)
        local ok, yes = pcall(function()
            if w.mapped ~= true or w.hidden == true then
                return false
            end
            if w.pinned == true then
                return true                         -- sticky (SUPER + Pause): on every workspace
            end
            local ws = w.workspace
            if not ws or ws.name == "special:minimized" then
                return false
            end
            local a = m.active_workspace
            if a and a.id == ws.id then
                return true
            end
            local sp = m.active_special_workspace
            return sp ~= nil and sp.id == ws.id
        end)
        return ok and yes == true
    end

    -- the focused window as "<screen> <x> <y> <w> <h>[ full]" - from its screen's top-left corner,
    -- in layout pixels, where it ends up should it still be moving - or just "<screen>" when no
    -- window you can see has the focus
    function S.focused()
        local w = hl.get_active_window()
        local okm, m = pcall(function() return (w and w.monitor) or hl.get_active_monitor() end)
        if not okm or not m then
            return ""
        end
        if w and not S.on_screen(w, m) then
            w = nil
            okm, m = pcall(hl.get_active_monitor)
            if not okm or not m then
                return ""
            end
        end
        local okn, name = pcall(function() return m.name end)
        name = (okn and type(name) == "string") and name or ""
        local b = w and box_of(w)
        local okp, mx, my = pcall(function() return m.x, m.y end)
        if b and okp and type(mx) == "number" and type(my) == "number" and b.w > 0 and b.h > 0 then
            local full = near(b, screen_box(m)) and " full" or ""
            return string.format("%s %d %d %d %d%s", name, math.floor(b.x - mx + 0.5), math.floor(b.y - my + 0.5),
                math.floor(b.w + 0.5), math.floor(b.h + 0.5), full)
        end
        return name
    end

    function S.set_busy(on)
        S.busy = on
        if S.esc then
            pcall(function() S.esc:set_enabled(on) end)
        end
    end

    -- Esc / SUPER + Escape while busy: cancel it (true), else nothing (false)
    function frameshell_speech_cancel()
        if not S.busy then
            return false
        end
        S.set_busy(false)
        S.send("cancel")
        return true
    end

    function S.press()
        if S.talking then
            return
        end
        S.held, S.talking = true, true
        S.send("start " .. S.focused())
    end

    -- Backspace up, SUPER still down
    function S.let_go()
        if S.talking then
            S.talking = false
            S.send("stop")
        end
    end

    -- "release": SUPER went up (its release bind above); "start": the shell's IPC (no keys held:
    -- the shell stops it itself); "busy" / "idle": the shell (services/Speech.qml) listens or
    -- works the text out now - Esc cancels it - or is done
    function frameshell_speech(what)
        return function()
            if what == "release" then
                if S.held then
                    S.held, S.talking = false, false
                    S.send("release")
                end
            elseif what == "start" then
                S.held = true
                S.send("start " .. S.focused())
            elseif what == "busy" then
                S.set_busy(true)
            elseif what == "idle" then
                S.set_busy(false)
            end
        end
    end

    hl.on("window.active", function()
        if S.held then
            pcall(function() S.send("window " .. S.focused()) end)
        end
    end)

    -- it closes the launcher / the emoji picker and starts at once (the focused window gets
    -- the text, and the keys are held only as long as you talk)
    launcher_immediate[S.press] = "ai"
    bind(mod .. " + BackSpace", S.press,  { description = "Speech to text (hold and talk, let go to type it)" })
    bind(mod .. " + BackSpace", S.let_go, { release = true, transparent = true })

    -- Esc cancels it - on only while the shell is busy with it, so Esc is the apps' otherwise.
    -- (Should this Hyprland not switch binds off, Esc is handed on to the focused window.)
    S.esc = hl.bind("Escape", function()
        if not frameshell_speech_cancel() then
            hl.dispatch(hl.dsp.send_shortcut({ mods = "", key = "Escape" }))
        end
    end, { description = "Cancel speech to text (while it listens or works it out)" })
    S.set_busy(false)
end

-- CTRL + S saves the quick note, like its Save button - on only while the pointer is on the open
-- note or you write in it: the shell (modules/QuickNote.qml) says so with frameshell_note("on") /
-- ("off"), CTRL + S is the apps' otherwise. It tells the shell on Hyprland's event socket:
-- "custom>>frameshell-note save". (Should this Hyprland not switch binds off, CTRL + S is handed
-- on to the focused window.)
do
    local N = { on = false, save = nil }

    function N.set(on)
        N.on = on
        if N.save then
            pcall(function() N.save:set_enabled(on) end)
        end
    end

    function frameshell_note(what)
        return function()
            N.set(what == "on")
        end
    end

    N.save = hl.bind("CTRL + S", function()
        if N.on then
            hl.dispatch(hl.dsp.event("frameshell-note save"))
        else
            hl.dispatch(hl.dsp.send_shortcut({ mods = "CTRL", key = "S" }))
        end
    end, { description = "Save the quick note to a file (with the pointer on it)" })
    N.set(false)
end

-- A click off the power menu or the calendar closes it. They leave the keyboard and the pointer to
-- the windows, so the clicks are told from here - only while one of them is open: the shell
-- (modules/UiIpc.qml) says so with frameshell_menu("on") / ("off") - on Hyprland's event socket:
-- "custom>>frameshell-menu click". The shell knows whether it was on the panel. The click goes on to
-- the window as always (non_consuming). No shortcut: no description, so the Settings app's
-- Keybinds page leaves it out.
-- So does the pointer jumping to a window that gets the focus ("Cursor follows focus" on: the
-- focus keys, with two windows or more): "custom>>frameshell-menu jump". Going to another
-- workspace the pointer stays where it is, and so do they.
do
    local M = { on = false, clicks = {} }

    function M.set(on)
        M.on = on
        for _, b in ipairs(M.clicks) do
            pcall(function() b:set_enabled(on) end)
        end
    end

    function frameshell_menu(what)
        return function()
            M.set(what == "on")
        end
    end

    for _, button in ipairs({ "mouse:272", "mouse:273", "mouse:274" }) do      -- left, right, middle
        M.clicks[#M.clicks + 1] = hl.bind(button, function()
            if M.on then
                hl.dispatch(hl.dsp.event("frameshell-menu click"))
            end
        end, { non_consuming = true, ignore_mods = true })
    end
    M.set(false)

    -- (the window is focused first, then the pointer goes to its middle)
    hl.on("window.active", function(w)
        if not M.on or not w then
            return
        end
        local okc, from = pcall(hl.get_cursor_pos)
        if not okc or not from then
            return
        end
        local x, y = from.x, from.y
        pcall(hl.timer, function()
            pcall(function()
                local to, b = hl.get_cursor_pos(), box_of(w)
                if M.on and to and b and math.abs(to.x - x) + math.abs(to.y - y) > 3
                    and math.abs(to.x - (b.x + b.w / 2)) <= 4 and math.abs(to.y - (b.y + b.h / 2)) <= 4 then
                    hl.dispatch(hl.dsp.event("frameshell-menu jump"))
                end
            end)
        end, { timeout = 1, type = "oneshot" })
    end)

    -- The pointer left the shell, last seen at x, y (modules/Overlay.qml). Is it still there? Then
    -- Hyprland gave it to a window that got the focus, without moving it: look again what is
    -- under it, so a block that is open while the pointer is on it stays open.
    function frameshell_pointer_left(x, y)
        return function()
            pcall(function()
                local c = hl.get_cursor_pos()
                if c and math.abs(c.x - x) < 2 and math.abs(c.y - y) < 2 then
                    hl.dispatch(hl.dsp.cursor.move({ x = c.x, y = c.y }))
                end
            end)
        end
    end
end

-- the wallpaper switcher in the island: previous / next wallpaper
bind(mod .. " + CTRL + left",  hl.dsp.exec_cmd(qs .. " ipc call wallpaper prev"), { description = "Previous wallpaper" })
bind(mod .. " + CTRL + right", hl.dsp.exec_cmd(qs .. " ipc call wallpaper next"), { description = "Next wallpaper" })
-- the theme switcher (the same place): Up = the next colour theme (to the right), Down = the previous one
bind(mod .. " + CTRL + up",    hl.dsp.exec_cmd(qs .. " ipc call theme next"),     { description = "Next colour theme" })
bind(mod .. " + CTRL + down",  hl.dsp.exec_cmd(qs .. " ipc call theme prev"),     { description = "Previous colour theme" })
-- (released Hyprland has no reload dispatcher yet, hl.dsp.reload_config only exists in git builds)
bind(mod .. " + SHIFT + R", hl.dsp.exec_cmd("hyprctl reload"),                { description = "Reload Hyprland config" })

-- mouse: SUPER + left / right drag moves / resizes a window
-- (off while the launcher or the app switcher is open: a click with SUPER held then closes it,
-- see update_mouse_binds)
mouse_binds[#mouse_binds + 1] = bind(mod .. " + mouse:272",  hl.dsp.window.drag(),   { mouse = true, description = "Move window (drag)" })
mouse_binds[#mouse_binds + 1] = bind(mod .. " + mouse:273",  hl.dsp.window.resize(), { mouse = true, description = "Resize window (drag)" })

-- Screenshots (the shell's screenshot screen, modules/Screenshot.qml). Delete these two if
-- you want Print to do nothing.
--   Print        the screen freezes: drag over an area (move it, drag its edges, right drag
--                resizes it), middle-click for the pencil / line / arrow / rectangle / text;
--                Enter saves it to
--                ~/Pictures/Screenshots and copies it, Esc cancels
--   Shift+Print  the screen the pointer is on, saved and copied the same way
-- Then a "Screenshot saved" notification: click it to see the file in Nautilus.
bind("Print",         screenshot,      { description = "Screenshot: area" })
bind("SHIFT + Print", screenshot_full, { description = "Screenshot: screen → file + clipboard" })

-- While the screenshot screen is open (its window, "frame-screenshot") no shortcut works - not
-- even SUPER + drag: Hyprland switches to a set of shortcuts of its own ("submap") with only
-- an emergency way out, SUPER + CTRL + ALT + Escape. It goes back the moment that window closes
-- - also if the shell should crash. (One window per screen: back when the last one closes.)
hl.define_submap("frame-screenshot", function()
    hl.bind("SUPER + CTRL + ALT + Escape", hl.dsp.submap("reset"), { description = "Leave the screenshot screen's shortcuts" })
end)
local shot_layers = 0

local function is_shot_layer(ls)
    local ok, ns = pcall(function() return ls.namespace end)
    return ok and ns == "frame-screenshot"
end

hl.on("layer.opened", function(ls)
    if is_shot_layer(ls) then
        shot_layers = shot_layers + 1
        if shot_layers == 1 then
            pcall(hl.dispatch, hl.dsp.submap("frame-screenshot"))
        end
    end
end)
hl.on("layer.closed", function(ls)
    if is_shot_layer(ls) then
        shot_layers = math.max(0, shot_layers - 1)
        if shot_layers == 0 then
            pcall(hl.dispatch, hl.dsp.submap("reset"))
        end
    end
end)

-- Volume / media keys of the keyboard (they also work on the lock screen: `locked`).
-- Delete this block if your keyboard handles them some other way.
-- (Every shortcut's `description` is what the Settings app's Keybinds page shows for it.)
bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true, description = "Volume up" })
bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true, description = "Volume down" })
bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, description = "Mute the sound" })
bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, description = "Mute the microphone" })
bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true, description = "Next track" })
bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Play / pause" })
bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Play / pause" })
bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true, description = "Previous track" })
-- Laptop screen brightness keys (Hyprland's defaults; a desktop monitor is set with the slider
-- in the top-left corner of the frame, over DDC/CI)
bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true, description = "Brightness up" })
bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true, description = "Brightness down" })


--------------------------------
---- WINDOW AND LAYER RULES ----
--------------------------------

-- The shell's own panels animate themselves, so Hyprland must not animate them as well.
hl.layer_rule({
    name    = "frame-no-anim",
    match   = { namespace = "^frame-" },
    no_anim = true,
})

-- Blur (the Settings app's Blur page, BLUR_* above). The shell changes both rules by their
-- names while it runs (modules/HyprSync.qml).
-- "Apply blur to windows" off (and no Bubble mode): no window is blurred
hl.window_rule({
    name    = "frame-window-blur",
    enabled = not WINDOW_BLUR,
    match   = { class = ".*" },
    no_blur = true,
})

-- A maximized or fullscreen window blurs what is really under it: the other windows, kept
-- there for see-through windows ("the other windows under a maximized or fullscreen one"
-- above). Behind a tiled window Hyprland blurs only a stored copy of the wallpaper
-- (decoration:blur:new_optimizations), as normally nothing else is under one; floating
-- windows already blur what is under them.
hl.window_rule({
    name  = "frame-blur-under-fullscreen",
    match = { fullscreen = true },
    xray  = false,
})
-- ... and while tiled windows slide over each other or make room for a new one ("frame-moving",
-- blur_live_while_moving above)
hl.window_rule({
    name  = "frame-blur-moving",
    match = { tag = "frame-moving" },
    xray  = false,
})

-- The password dialog, the shut down / log out question, the Wi-Fi / Bluetooth card, the app
-- switcher, the launcher, the emoji picker, the AI chat, speech to text's capsule and the black of logging out fade (and zoom) in by
-- themselves; should Hyprland animate them anyway, it may only fade - never slide them in
-- from an edge.
hl.layer_rule({
    name      = "frame-popups-fade",
    match     = { namespace = "^frame-(auth|confirm|network|switcher|launcher|screenshot|emoji|curtain|speech|ai)$" },
    no_anim   = true,
    animation = "fade",
})

-- the colour picker (click the block in the top-right corner) freezes the screen at once
hl.layer_rule({
    name    = "hyprpicker-no-anim",
    match   = { namespace = "^hyprpicker$" },
    no_anim = true,
})

-- apps may not maximize themselves
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- floating windows are never smaller than 150 x 150 px
hl.window_rule({
    name     = "minimum-window-size",
    match    = { float = true },
    min_size = { 150, 150 },
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus  = true,
    no_shadow = true,                     -- invisible helper windows: no shadow floating in the air
})

-- no screen lock / screen off while something is fullscreen (video, games). Only windows that
-- are told they are fullscreen (client state 2, or 3 = maximized + fullscreen): a maximized
-- window (SUPER + F) does not keep the screen on.
for _, client in ipairs({ 2, 3 }) do
    hl.window_rule({
        name  = "idle-inhibit-fullscreen-" .. client,
        match = { fullscreen_state_client = client },
        idle_inhibit = "fullscreen",
    })
end

-- small helper windows float in the middle instead of being tiled
hl.window_rule({
    name  = "float-helpers",
    match = { class = [[^(org\.pulseaudio\.pavucontrol|pavucontrol|nm-connection-editor|blueman-manager|org\.gnome\.Calculator|qt5ct|qt6ct|kvantummanager|nwg-look|xdg-desktop-portal-gtk|.*[Pp]olkit.*)$]] },
    float  = true,
    center = true,
})

-- file dialogs float in the middle, too
hl.window_rule({
    name  = "float-file-dialogs",
    match = { title = [[^(Open File|Open Folder|Save File|Save As|Select.*|Choose.*|File Upload|File Operation Progress|Confirm to replace files|Rename.*)$]] },
    float  = true,
    center = true,
    size   = "900 600",
})

-- Firefox picture-in-picture stays small and on top
hl.window_rule({
    name  = "firefox-pip",
    match = { title = "^(Picture-in-Picture)$" },
    float = true,
    pin   = true,
    size  = "480 270",
})
