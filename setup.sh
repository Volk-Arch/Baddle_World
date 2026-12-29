#!/usr/bin/env bash
set -euo pipefail

VERSION="4.5.1-stable"
ROOT="$(cd "$(dirname "$0")" && pwd)"
ENGINE_DIR="$ROOT/.engine"
OS="$(uname -s)"
ARCH="$(uname -m)"

mkdir -p "$ENGINE_DIR"

if [ "$OS" = "Linux" ]; then
    case "$ARCH" in
        x86_64|amd64) BIN="Godot_v${VERSION}_linux.x86_64" ;;
        aarch64|arm64) BIN="Godot_v${VERSION}_linux.arm64" ;;
        *) echo "Неподдерживаемая архитектура Linux: $ARCH" >&2; exit 1 ;;
    esac
    ARCHIVE="${BIN}.zip"
    TARGET="$ENGINE_DIR/$BIN"
    if [ ! -x "$TARGET" ]; then
        URL="https://github.com/godotengine/godot-builds/releases/download/${VERSION}/${ARCHIVE}"
        echo "Скачиваю Godot ${VERSION} ($ARCH)..."
        curl -fL "$URL" -o "$ENGINE_DIR/$ARCHIVE"
        unzip -oq "$ENGINE_DIR/$ARCHIVE" -d "$ENGINE_DIR"
        rm -f "$ENGINE_DIR/$ARCHIVE"
        chmod +x "$TARGET"
    fi
    echo "Готово: $TARGET"
    "$TARGET" --version
elif [ "$OS" = "Darwin" ]; then
    ARCHIVE="Godot_v${VERSION}_macos.universal.zip"
    APP="$ENGINE_DIR/Godot.app"
    TARGET="$APP/Contents/MacOS/Godot"
    if [ ! -x "$TARGET" ]; then
        URL="https://github.com/godotengine/godot-builds/releases/download/${VERSION}/${ARCHIVE}"
        echo "Скачиваю Godot ${VERSION} (macOS universal)..."
        curl -fL "$URL" -o "$ENGINE_DIR/$ARCHIVE"
        unzip -oq "$ENGINE_DIR/$ARCHIVE" -d "$ENGINE_DIR"
        rm -f "$ENGINE_DIR/$ARCHIVE"
    fi
    echo "Готово: $TARGET"
    "$TARGET" --version
else
    echo "Для Windows используйте PowerShell: .\\setup.ps1" >&2
    exit 1
fi
