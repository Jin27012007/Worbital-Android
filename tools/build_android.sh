#!/usr/bin/env bash
# Exporta o APK Android (preset "Android", sem Gradle; arm64-v8a e armeabi-v7a).
# Requisitos: templates de exportação Android do Godot 4.5.1 instalados, um SDK com
# platform-tools/adb e build-tools/<versão>/apksigner configurado nas Editor Settings
# (export/android/android_sdk_path) e um JDK.
# Assinatura de release pelas variáveis de ambiente do Godot:
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH, GODOT_ANDROID_KEYSTORE_RELEASE_USER,
#   GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
# Uso: GODOT=/caminho/godot tools/build_android.sh [saida.apk]
set -euo pipefail
GODOT="${GODOT:-godot}"
OUT="${1:-export/android/astral_front.apk}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT" "$OUT.idsig"
"$GODOT" --headless --path . --export-release "Android" "$OUT"
rm -f "$OUT.idsig"
ls -la "$OUT"
