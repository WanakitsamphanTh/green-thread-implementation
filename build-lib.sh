#!/usr/bin/env bash
set -euo pipefail

BUILD_DIR=lib
SRC_DIR=src
INCLUDE_DIR=include
TARGET=test

mkdir -p "$BUILD_DIR"

OBJECTS=()

# Assemble all .asm files
for src in "$SRC_DIR"/*.asm; do
    obj="$BUILD_DIR/$(basename "${src%.asm}").o"
    echo "[NASM] $src"
    nasm -f elf64 -g -F dwarf "$src" -o "$obj"
    OBJECTS+=("$obj")
done

# Compile all .c files
#for src in "$SRC_DIR"/*.c; do
#    obj="$BUILD_DIR/$(basename "${src%.c}").o"
#    echo "[CC] $src"
#    gcc \
#        -std=c17 \
#       -Wall \
#       -Wextra \
#        -g \
#        -fno-pie \
#        -no-pie \
#        -I"$INCLUDE_DIR" \
#        -c "$src" \
#        -o "$obj"
#
#    OBJECTS+=("$obj")
#done

# Link
#echo "[LD] $TARGET"
#gcc \
#    -no-pie \
#    "${OBJECTS[@]}" \
#    -o "$BUILD_DIR/$TARGET"

echo
echo "Build complete."
echo "Run with:"
echo "  ./$BUILD_DIR/$TARGET"