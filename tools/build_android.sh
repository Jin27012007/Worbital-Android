#!/usr/bin/env bash
# Exporta o APK Android (preset "Android", sem Gradle; arm64-v8a e armeabi-v7a).
# Requisitos: templates de exportação Android do Godot 4.5.1 instalados, um SDK com
# platform-tools/adb e build-tools/<versão>/apksigner configurado nas Editor Settings
# (export/android/android_sdk_path) e um JDK.
# Assinatura de release: por padrão, a chave do projeto em keystore/ (projeto pessoal; a
# chave fica no repositório para que toda versão nova atualize a instalada). Pode ser
# trocada pelas variáveis GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER e _PASSWORD.
# Uso: GODOT=/caminho/godot tools/build_android.sh [saida.apk]
set -euo pipefail
GODOT="${GODOT:-godot}"
OUT="${1:-export/android/astral_front.apk}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-$ROOT/keystore/astral_front_release.keystore}"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-astralfront}"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-astralfront}"
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT" "$OUT.idsig"
"$GODOT" --headless --path . --export-release "Android" "$OUT"
rm -f "$OUT.idsig"
ls -la "$OUT"
