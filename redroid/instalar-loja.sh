#!/usr/bin/env bash
# Instala o Aurora Store (loja open source, do F-Droid) nos Androids (só em um: SO=N).
# Ele baixa apps (ex.: Instagram) direto dos servidores do Google Play, já com APKs divididos.
set -euo pipefail
vc=$(curl -fsS https://f-droid.org/api/v1/packages/com.aurora.store | python3 -c 'import sys,json;print(json.load(sys.stdin)["suggestedVersionCode"])')
apk="$HOME/Downloads/aurora-store-$vc.apk"
[ -f "$apk" ] || curl -fL --progress-bar -o "$apk" "https://f-droid.org/repo/com.aurora.store_$vc.apk"
"$(dirname "$0")/instalar.sh" "$apk"
