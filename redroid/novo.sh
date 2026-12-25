#!/usr/bin/env bash
# Cria um Android novo para uma conta, já com nome, fuso de SP e Aurora Store.
# Uso: ./novo.sh "Tomei - Fulano"
set -euo pipefail
export PATH="$HOME/Android/Sdk/platform-tools:$PATH"
cd "$(dirname "$0")"
nome="${1:?uso: $0 \"Nome da conta\"}"
grep -qxF "$nome" contas.txt && { echo "já existe: $nome"; exit 1; }
n=$(( $(wc -l < contas.txt) + 1 ))
[ "$n" -le 9 ] || { echo "máximo de 9 (portas 5551-5559)"; exit 1; }
cat >> compose.yml <<YML
  conta$n:
    <<: *android
    container_name: android-conta$n
    ports: ["127.0.0.1:555$n:5555"]
    volumes: ["./data/conta$n:/data"]
YML
docker compose config -q
echo "$nome" >> contas.txt
docker compose up -d "conta$n"
adb connect "127.0.0.1:555$n" >/dev/null
adb -s "127.0.0.1:555$n" wait-for-device shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 1; done'
adb -s "127.0.0.1:555$n" shell "setprop persist.sys.timezone America/Sao_Paulo; settings put system time_12_24 24; settings put global device_name '$nome'"
SO=$n ./instalar-loja.sh
./tela.sh "$n"
echo "pronto: conta$n = $nome (adb 127.0.0.1:555$n)"
