#!/usr/bin/env bash
# Abre a tela de um ou mais Androids. Uso: ./tela.sh [N ...]  (sem argumento abre todos)
# Linha N de contas.txt = nome da janela do contaN (adb 127.0.0.1:555N).
set -euo pipefail
export PATH="$HOME/Android/Sdk/platform-tools:$PATH"
cd "$(dirname "$0")"
mapfile -t NOMES < contas.txt
# Docker é sob demanda: após reboot os containers só voltam aqui
docker compose up -d --wait >/dev/null 2>&1 || docker compose up -d
[ $# -gt 0 ] || set -- $(seq 1 ${#NOMES[@]})
for i in "$@"; do
  pgrep -f "scrcpy -s 127.0.0.1:555$i " >/dev/null && continue  # janela já aberta
  adb connect "127.0.0.1:555$i" >/dev/null
  adb -s "127.0.0.1:555$i" wait-for-device shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 1; done'
  scrcpy -s "127.0.0.1:555$i" --window-title "${NOMES[$((i-1))]}" --max-fps 30 --no-audio >/dev/null 2>&1 &
done
