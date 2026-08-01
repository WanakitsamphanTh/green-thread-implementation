#!/usr/bin/env bash
set -euo pipefail

LIB=lib
BUILD_DIR=test
SRC_DIR=c
INCLUDE_DIR=include
TARGET=test-c

mkdir -p "$BUILD_DIR"

OBJECTS=()

# Compile all .c files
for src in "$SRC_DIR"/*.c; do
    obj="$BUILD_DIR/$(basename "${src%.c}").o"
    echo "[CC] $src"
    gcc \
        -std=c17 \
        -Wall \
        -Wextra \
        -g \
        -fno-pie \
        -no-pie \
        -I"$INCLUDE_DIR" \
        -c "$src" \
        -o "$obj"

    OBJECTS+=("$obj")
done

for obj in "$LIB"/*.o; do
    OBJECTS+=("$obj")
done

# Link
echo "[LD] $TARGET"
gcc \
    -no-pie \
    "${OBJECTS[@]}" \
    -o "$BUILD_DIR/$TARGET"

echo
echo "Build complete."
echo "Run with:"
echo "  ./$BUILD_DIR/$TARGET"