#!/usr/bin/env bash
# Abre a tela de um ou mais Androids. Uso: ./tela.sh [1|2|3 ...]  (sem argumento abre os 3)
set -euo pipefail
export PATH="$HOME/Android/Sdk/platform-tools:$PATH"
cd "$(dirname "$0")"
# Docker é sob demanda: após reboot os containers só voltam aqui
docker compose up -d --wait >/dev/null 2>&1 || docker compose up -d
for n in "${@:-1 2 3}"; do
  for i in $n; do
    adb connect "127.0.0.1:555$i" >/dev/null
    adb -s "127.0.0.1:555$i" wait-for-device shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 1; done'
    scrcpy -s "127.0.0.1:555$i" --window-title "conta$i" --max-fps 30 --no-audio >/dev/null 2>&1 &
  done
done
