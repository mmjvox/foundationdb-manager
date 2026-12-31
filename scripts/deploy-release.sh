#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-${ROOT_DIR}/build/Release}"
DEPLOY_DIR="${DEPLOY_DIR:-${BUILD_DIR}/deploy}"

if [[ ! -d "$BUILD_DIR" ]]; then
  echo "Error: build directory not found: $BUILD_DIR" >&2
  echo "Run ./scripts/build-release-conan.sh or ./scripts/build-release.sh first." >&2
  exit 1
fi

echo "==> Installing/deploying into ${DEPLOY_DIR}..."
cmake --install "$BUILD_DIR" --prefix "$DEPLOY_DIR"

echo "==> Ensuring ${DEPLOY_DIR}/bin/fdblib exists..."
mkdir -p "${DEPLOY_DIR}/bin/fdblib"

if [[ -n "${QT_PREFIX:-}" && -f "${QT_PREFIX}/plugins/platforms/libqwayland.so" ]]; then
  mkdir -p "${DEPLOY_DIR}/plugins/platforms"
  cp -n "${QT_PREFIX}/plugins/platforms/libqwayland.so" "${DEPLOY_DIR}/plugins/platforms/" || true
fi

if [[ -d "${DEPLOY_DIR}/plugins/platforms" ]]; then
  chmod +x "${DEPLOY_DIR}/plugins/platforms/"*.so 2>/dev/null || true
fi

echo "==> Deploy complete: ${DEPLOY_DIR}/bin/fdb-manager"
echo "==> Drop libfdb_c_*.so versions into: ${DEPLOY_DIR}/bin/fdblib/"
