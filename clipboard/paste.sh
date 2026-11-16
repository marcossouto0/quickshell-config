#!/usr/bin/env sh
# [cabeçalho] paste.sh — Cola no app focado: manda Ctrl+V (ou Ctrl+Shift+V em terminal) pelo
# próprio Hyprland (hl.dsp.send_shortcut), sem precisar de wtype. Chamado por ClipState.qml.
sleep 0.15
cls=$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // ""' | tr 'A-Z' 'a-z')
case "$cls" in
  kitty|*alacritty*|foot|footclient|*wezterm*|*konsole*|*terminal*|xterm|ghostty|com.mitchellh.ghostty|clipse)
    mods="CTRL SHIFT" ;;
  *) mods="CTRL" ;;
esac
hyprctl dispatch "hl.dsp.send_shortcut({ mods = \"$mods\", key = \"V\" })" >/dev/null
