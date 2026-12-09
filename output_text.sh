#!/usr/bin/env bash
# Shared output helpers, sourced by the toggle scripts.
#
# On X11, xdotool types the text into the focused window. Under Wayland, GNOME does
# not let one app type into another without root-level tools, so the text is copied
# to the clipboard instead and a notification asks the user to paste it.

is_wayland() {
    [ "$XDG_SESSION_TYPE" = "wayland" ] || [ -n "$WAYLAND_DISPLAY" ]
}

# Map typographic punctuation to ASCII so xdotool never has to remap a scratch keycode
asciify() {
    sed -e "s/[‘’ʼ]/'/g" -e 's/[“”]/"/g' -e 's/[–—]/-/g' -e 's/…/.../g' -e 's/\xC2\xA0/ /g'
}

# Type (X11) or copy (Wayland) the given text
output_text() {
    local text="$1"
    if is_wayland; then
        if command -v wl-copy >/dev/null 2>&1; then
            printf %s "$text" | wl-copy
            notify-send "Voice Agent" "Copied to clipboard - press Ctrl+V (Ctrl+Shift+V in terminals) to paste"
        else
            notify-send "Voice Agent Error" "Wayland session: install wl-clipboard to get dictation output"
        fi
    else
        xdotool type --delay 1 "$(printf %s "$text" | asciify)"
    fi
}

# Print the current primary selection (selected text), if any
selected_text() {
    if is_wayland; then
        wl-paste --primary --no-newline 2>/dev/null
    else
        xclip -selection primary -o 2>/dev/null
    fi
}
