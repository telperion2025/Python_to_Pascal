#!/bin/sh
# Provision the ONNX Runtime 1.20.0 native library for the
# OnnxRuntime FPC unit. The binaries are NOT vendored in git
# (~70 MB across platforms); this script downloads the pinned
# official Microsoft release tarball for the host platform,
# verifies its SHA-256, and installs the library under
# units/fpc/OnnxRuntime/lib/<platform>/ where the unit's
# loader looks for it. CI runs this before the test suites.
set -eu

VERSION=1.20.0
BASE_URL="https://github.com/microsoft/onnxruntime/releases/download/v${VERSION}"

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)
DEST="${ROOT}/units/fpc/OnnxRuntime/lib"

OS=$(uname -s)
ARCH=$(uname -m)

case "${OS}/${ARCH}" in
  Linux/x86_64)
    SUBDIR=linux-x86_64
    ASSET="onnxruntime-linux-x64-${VERSION}.tgz"
    SHA256=aa70d48b22e264b82e83f63245b51ddc9a47ae4a3a66903efaff1ba68b7b5930
    INNER_LIB="onnxruntime-linux-x64-${VERSION}/lib/libonnxruntime.so.${VERSION}"
    INSTALL_NAME=libonnxruntime.so
    ;;
  Linux/aarch64)
    # Digest recorded from the official GitHub release download over HTTPS
    # on a GitHub ubuntu-24.04-arm runner (2026-12-15).
    SUBDIR=linux-aarch64
    ASSET="onnxruntime-linux-aarch64-${VERSION}.tgz"
    SHA256=b4d7c6e2c45f8edabe5d28e9bc59ec8d5a4a4af36660cda16e94b2ad85f2a52a
    INNER_LIB="onnxruntime-linux-aarch64-${VERSION}/lib/libonnxruntime.so.${VERSION}"
    INSTALL_NAME=libonnxruntime.so
    ;;
  Darwin/arm64)
    SUBDIR=darwin-aarch64
    ASSET="onnxruntime-osx-arm64-${VERSION}.tgz"
    SHA256=2bcfaafa9ff0a3a94f78e3af2f135ffde5bb2d79b08e83a50dbc450b0d20ddae
    INNER_LIB="onnxruntime-osx-arm64-${VERSION}/lib/libonnxruntime.${VERSION}.dylib"
    INSTALL_NAME=libonnxruntime.dylib
    ;;
  Darwin/x86_64)
    SUBDIR=darwin-x86_64
    ASSET="onnxruntime-osx-x86_64-${VERSION}.tgz"
    SHA256=d28e603b47b74050f2c30a7069bf3fb371cfba7205d7771f22cabc7b02953757
    INNER_LIB="onnxruntime-osx-x86_64-${VERSION}/lib/libonnxruntime.${VERSION}.dylib"
    INSTALL_NAME=libonnxruntime.dylib
    ;;
  MINGW*/x86_64|MSYS*/x86_64|CYGWIN*/x86_64)
    # Windows under Git Bash/MSYS. The release is a zip; the digest was
    # recorded from the official GitHub release download over HTTPS on a
    # GitHub Windows runner (2026-12-15), as for the other platforms.
    SUBDIR=windows-x86_64
    ASSET="onnxruntime-win-x64-${VERSION}.zip"
    SHA256=b372de85cedd9387a0d4386b982265e8420e5bcc2f29394317e76525b832942e
    INNER_LIB="onnxruntime-win-x64-${VERSION}/lib/onnxruntime.dll"
    INSTALL_NAME=onnxruntime.dll
    ;;
  *)
    echo "provision_onnxruntime: unsupported platform ${OS}/${ARCH}" >&2
    echo "Download onnxruntime ${VERSION} for your platform manually," >&2
    echo "verify its SHA-256 (see NOTICE.md), and set ORT_LIB_PATH." >&2
    exit 1
    ;;
esac

TMPDIR_WORK=$(mktemp -d)
trap 'rm -rf "${TMPDIR_WORK}"' EXIT INT TERM

echo "provision_onnxruntime: downloading ${ASSET}"
curl -fsSL -o "${TMPDIR_WORK}/${ASSET}" "${BASE_URL}/${ASSET}"

if command -v sha256sum >/dev/null 2>&1; then
  ACTUAL=$(sha256sum "${TMPDIR_WORK}/${ASSET}" | awk '{print $1}')
else
  ACTUAL=$(shasum -a 256 "${TMPDIR_WORK}/${ASSET}" | awk '{print $1}')
fi
if [ "${ACTUAL}" != "${SHA256}" ]; then
  echo "provision_onnxruntime: SHA-256 mismatch for ${ASSET}" >&2
  echo "  expected ${SHA256}" >&2
  echo "  actual   ${ACTUAL}" >&2
  exit 1
fi
echo "provision_onnxruntime: SHA-256 verified"

case "${ASSET}" in
  *.zip) unzip -q "${TMPDIR_WORK}/${ASSET}" -d "${TMPDIR_WORK}" ;;
  *) tar -xzf "${TMPDIR_WORK}/${ASSET}" -C "${TMPDIR_WORK}" ;;
esac
SRC="${TMPDIR_WORK}/${INNER_LIB}"
if [ ! -f "${SRC}" ]; then
  echo "provision_onnxruntime: ${INNER_LIB} not found in tarball" >&2
  exit 1
fi

mkdir -p "${DEST}/${SUBDIR}"
cp "${SRC}" "${DEST}/${SUBDIR}/${INSTALL_NAME}"
chmod +x "${DEST}/${SUBDIR}/${INSTALL_NAME}"
echo "provision_onnxruntime: installed ${DEST}/${SUBDIR}/${INSTALL_NAME}"
