#!/usr/bin/env bash
# Shared output helpers, sourced by the toggle scripts.
#
# On X11, xdotool types the text into the focused window. Under Wayland, xdotool can't
# reach native windows, so dotool types through a kernel virtual keyboard (/dev/uinput)
# when it is installed and permitted; otherwise the text is copied to the clipboard and
# a notification asks the user to paste it.

is_wayland() {
    [ "$XDG_SESSION_TYPE" = "wayland" ] || [ -n "$WAYLAND_DISPLAY" ]
}

# Map typographic punctuation to ASCII so xdotool never has to remap a scratch keycode
asciify() {
    sed -e "s/[‘’ʼ]/'/g" -e 's/[“”]/"/g' -e 's/[–—]/-/g' -e 's/…/.../g' -e 's/\xC2\xA0/ /g'
}

can_use_dotool() {
    command -v dotool >/dev/null 2>&1 && [ -w /dev/uinput ]
}

# Turn text into dotool actions: one "type" per line, with "key enter" between lines
dotool_actions() {
    local first=1 line
    printf '%s\n' "$1" | asciify | while IFS= read -r line; do
        [ $first -eq 1 ] || echo "key enter"
        first=0
        [ -n "$line" ] && printf 'type %s\n' "$line"
    done
}

# Prefer a running dotoold (no virtual-device startup delay), else a one-shot dotool
dotool_type() {
    if command -v dotoolc >/dev/null 2>&1 && dotool_actions "$1" | dotoolc 2>/dev/null; then
        return 0
    fi
    dotool_actions "$1" | dotool
}

# Collapse a repeated XKB layout list (e.g. "us,us", which IBus re-applies after resume) to a
# single layout. Extra layout groups make xdotool remap keys and type visibly slower. Lists
# with genuinely different layouts (e.g. "us,de") are left alone.
collapse_duplicate_layout() {
    local layouts first
    layouts=$(setxkbmap -query 2>/dev/null | awk '/^layout:/ {print $2}')
    case "$layouts" in *,*) ;; *) return 0 ;; esac
    first=${layouts%%,*}
    if [ -z "$(printf %s "$layouts" | tr ',' '\n' | grep -vxF "$first")" ]; then
        setxkbmap "$first"
    fi
}

# Type (X11, or Wayland with dotool) or copy (Wayland fallback) the given text
output_text() {
    local text="$1"
    if is_wayland; then
        if can_use_dotool; then
            dotool_type "$text"
        elif command -v wl-copy >/dev/null 2>&1; then
            printf %s "$text" | wl-copy
            notify-send "Voice Agent" "Copied to clipboard - press Ctrl+V (Ctrl+Shift+V in terminals) to paste"
        else
            notify-send "Voice Agent Error" "Wayland session: install wl-clipboard to get dictation output"
        fi
    else
        collapse_duplicate_layout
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
