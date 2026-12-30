#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

USE_CONAN_FDB="${USE_CONAN_FDB:-True}"
FDB_SHARED="${FDB_SHARED:-False}"
BUILD_TESTS="${BUILD_TESTS:-True}"

CONAN_OPTS=(
  -s build_type=Release
  -o "&:use_conan_fdb=${USE_CONAN_FDB}"
  -o "&:build_tests=${BUILD_TESTS}"
)

if [[ -n "${QT_PREFIX:-}" ]]; then
  CONAN_OPTS+=(-o "&:qt_prefix=${QT_PREFIX}")
fi

if [[ "${USE_CONAN_FDB}" == "True" ]]; then
  CONAN_OPTS+=(-o "foundationdb-client/*:shared=${FDB_SHARED}")
fi

echo "==> Building fdb-manager (Release) with Conan..."
conan build . "${CONAN_OPTS[@]}" --build=missing

if [[ "${BUILD_TESTS}" == "True" ]]; then
  echo "==> Running CTest..."
  ctest --test-dir build/Release --output-on-failure
fi

echo "==> Build complete: ${ROOT_DIR}/build/Release/fdb-manager"
