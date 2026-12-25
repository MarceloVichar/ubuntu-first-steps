#!/usr/bin/env bash
# Instala um APK (ou vários, para app dividido) em todos os Androids de contas.txt.
# Uso: ./instalar.sh app.apk [split2.apk ...]   Só em um: SO=N ./instalar.sh app.apk
set -euo pipefail
export PATH="$HOME/Android/Sdk/platform-tools:$PATH"
cd "$(dirname "$0")"
[ $# -ge 1 ] || { echo "uso: $0 app.apk [mais.apk ...]"; exit 1; }
apks=(); for a in "$@"; do apks+=("$(realpath "$a")"); done
for i in ${SO:-$(seq 1 "$(wc -l < contas.txt)")}; do
  adb connect "127.0.0.1:555$i" >/dev/null
  echo "conta$i ($(sed -n "${i}p" contas.txt)):"; adb -s "127.0.0.1:555$i" install-multiple -r "${apks[@]}"
done
