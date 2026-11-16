#!/usr/bin/env sh
# [cabeçalho] scan.sh — Lista TODOS os .desktop de todas as pastas XDG (inclui flatpak e snap mesmo
# se não estiverem no XDG_DATA_DIRS). Saída: uma linha por arquivo, campos separados por \037:
# id, arquivo, Type, Name, GenericName, Keywords, Exec, Icon, Terminal, NoDisplay, Hidden, OnlyShowIn, NotShowIn, TryExec
# TryExec vira "!missing" se o programa não existe. Name/GenericName/Keywords preferem pt_BR > pt > padrão. Quem decide o que aparece é Launcher.qml.
dirs="${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:$HOME/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:/var/lib/snapd/desktop:/usr/share"
printf '%s\n' "$dirs" | tr ':' '\n' | while read -r d; do
  d=${d%/}; [ -n "$d" ] && [ -d "$d/applications" ] && echo "$d/applications"
done | awk '!s[$0]++' | while read -r a; do
  find -L "$a" -name '*.desktop' -type f 2>/dev/null | while read -r f; do printf '%s\t%s\n' "$a" "$f"; done
done | awk -F'\t' '
  function flush() {
    if (file == "") return
    if (!(id in seen)) {
      seen[id] = 1
      nm = v["Name[pt_BR]"] != "" ? v["Name[pt_BR]"] : (v["Name[pt]"] != "" ? v["Name[pt]"] : v["Name"])
      gn = v["GenericName[pt_BR]"] != "" ? v["GenericName[pt_BR]"] : (v["GenericName[pt]"] != "" ? v["GenericName[pt]"] : v["GenericName"])
      kw = v["Keywords"] ";" v["Keywords[pt_BR]"] ";" v["Keywords[pt]"]
      te = v["TryExec"]
      if (te != "" && te !~ /\x27/ && system("command -v \x27" te "\x27 >/dev/null 2>&1") != 0) te = "!missing"
      printf "%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\n", id, file, v["Type"], nm, gn, kw, v["Exec"], v["Icon"], v["Terminal"], v["NoDisplay"], v["Hidden"], v["OnlyShowIn"], v["NotShowIn"], te
    }
    delete v; file = ""
  }
  {
    flush()
    dir = $1; file = $2
    id = substr(file, length(dir) + 2); gsub("/", "-", id); sub(/\.desktop$/, "", id)
    ing = 0
    while ((getline line < file) > 0) {
      if (line ~ /^\[/) { ing = (line == "[Desktop Entry]"); continue }
      if (!ing) continue
      p = index(line, "="); if (p == 0) continue
      k = substr(line, 1, p - 1); gsub(/[ \t]+$/, "", k)
      val = substr(line, p + 1); sub(/^[ \t]+/, "", val)
      if (!(k in v)) v[k] = val
    }
    close(file)
  }
  END { flush() }'
