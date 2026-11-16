#!/usr/bin/env sh
# [cabeçalho] apply.sh — Aplica um papel de parede e salva pra próxima vez que ligar.
# Uso: apply.sh <imagem> <monitor|both> <lista de monitores separada por vírgula>
# Com awww/swww instalado: transição suave. Sem: hyprpaper (troca na hora).
# Persistência: reescreve ~/.config/hypr/hyprpaper.conf (backup .bak-wallpicker na 1ª vez),
# que o hyprpaper lê no login (startup.lua roda `hyprpaper`).
set -eu
img=$1; target=$2; mons=$3
conf="$HOME/.config/hypr/hyprpaper.conf"

if [ "$target" = both ]; then list=$(echo "$mons" | tr ',' ' '); else list=$target; fi

tool=""
for t in awww swww; do command -v "$t" >/dev/null 2>&1 && { tool=$t; break; }; done
if [ -n "$tool" ] && "$tool" query >/dev/null 2>&1; then
  for m in $list; do "$tool" img -o "$m" "$img" --transition-type grow --transition-pos center --transition-duration 1 --transition-fps 60; done
else
  for m in $list; do hyprctl hyprpaper wallpaper "$m,$img,cover" >/dev/null; done
fi

# ---- salva no hyprpaper.conf (mantém os outros monitores como estão) ----
[ -f "$conf.bak-wallpicker" ] || cp -L "$conf" "$conf.bak-wallpicker" 2>/dev/null || true
cur=$(hyprctl hyprpaper listactive 2>/dev/null || true)
tmp=$(mktemp)
{
  echo "# gerado por ~/.config/quickshell/wallpicker (backup: hyprpaper.conf.bak-wallpicker)"
  for m in $(echo "$mons" | tr ',' ' '); do
    p=$(printf '%s\n' "$cur" | sed -n "s|^$m: ||p" | head -1)
    case " $list " in *" $m "*) p=$img ;; esac
    [ -n "$p" ] || p=$img
    printf 'wallpaper {\n    monitor = %s\n    path = %s\n    fit_mode = cover\n}\n\n' "$m" "$p"
  done
} > "$tmp"
cat "$tmp" > "$conf"   # escreve pelo symlink (dotfiles) sem trocar o arquivo
rm -f "$tmp"
