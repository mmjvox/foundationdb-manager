#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-${ROOT_DIR}/build/release-cmake}"
BUILD_TESTS="${BUILD_TESTS:-ON}"

CMAKE_ARGS=(
  -S "$ROOT_DIR"
  -B "$BUILD_DIR"
  -G Ninja
  -DCMAKE_BUILD_TYPE=Release
  -DFDB_MANAGER_USE_CONAN_FDB=OFF
  -DFDB_MANAGER_BUILD_TESTS="${BUILD_TESTS}"
)

if [[ -n "${QT_PREFIX:-}" ]]; then
  CMAKE_ARGS+=(-DCMAKE_PREFIX_PATH="${QT_PREFIX}")
fi

echo "==> Configuring fdb-manager (Release, CMake)..."
cmake "${CMAKE_ARGS[@]}"

echo "==> Building..."
cmake --build "$BUILD_DIR"

if [[ "${BUILD_TESTS}" == "ON" ]]; then
  echo "==> Running CTest..."
  ctest --test-dir "$BUILD_DIR" --output-on-failure
fi

echo "==> Build complete: ${BUILD_DIR}/fdb-manager"
