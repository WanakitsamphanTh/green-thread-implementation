#!/usr/bin/env bash
set -euo pipefail

BUILD_DIR=lib
SRC_DIR=src
INCLUDE_DIR=include

mkdir -p "$BUILD_DIR"

OBJECTS=()

# Assemble all .asm files
for src in "$SRC_DIR"/*.asm; do
    obj="$BUILD_DIR/$(basename "${src%.asm}").o"
    echo "[NASM] $src"
    nasm -f elf64 -g -F dwarf "$src" -o "$obj"
    OBJECTS+=("$obj")
done


echo
echo "Build complete."
echo "build directory:"
echo "  ./$BUILD_DIR"