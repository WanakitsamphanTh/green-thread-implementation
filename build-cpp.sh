#!/usr/bin/env bash
set -euo pipefail

LIB_DIR=lib
BUILD_DIR=test
SRC_DIR=cpp/src
INCLUDE_DIR=(-I"$PWD/include" -I"$PWD/cpp/include")
TARGET=test-cpp

mkdir -p "$BUILD_DIR"

OBJECTS=()

# Compile all .cpp files
for src in "$SRC_DIR"/*.cpp; do
    obj="$BUILD_DIR/$(basename "${src%.cpp}").o"
    echo "[CC] $src"
    g++ \
        -std=c++17 \
        -Wall \
        -Wextra \
        -g \
        -fno-pie \
        -no-pie \
        "${INCLUDE_DIR[@]}" \
        -c "$src" \
        -o "$obj"

    OBJECTS+=("$obj")
done

for obj in "$LIB_DIR"/*.o; do
    OBJECTS+=("$obj")
done

# Link
echo "[LD] $TARGET"
g++ \
    -no-pie \
    "${OBJECTS[@]}" \
    -o "$BUILD_DIR/$TARGET"

echo
echo "Build complete."
echo "Run with:"
echo "  ./$BUILD_DIR/$TARGET"