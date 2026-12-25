#!/usr/bin/env bash
# Instala um APK (ou vários, para app dividido) nos 3 Androids. Uso: ./instalar.sh app.apk [split2.apk ...]
set -euo pipefail
export PATH="$HOME/Android/Sdk/platform-tools:$PATH"
[ $# -ge 1 ] || { echo "uso: $0 app.apk [mais.apk ...]"; exit 1; }
for i in 1 2 3; do
  adb connect "127.0.0.1:555$i" >/dev/null
  echo "conta$i:"; adb -s "127.0.0.1:555$i" install-multiple -r "$@"
done
