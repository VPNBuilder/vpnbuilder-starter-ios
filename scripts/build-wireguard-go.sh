#!/bin/bash
# SPDX-License-Identifier: MIT
#
# Builds Packages/WireGuardKit/Frameworks/WireGuardKitGo.xcframework: the
# wireguard-go bridge (libwg-go.a + wireguard.h) that WireGuardKit links.
#
# Slices: iOS device (arm64), iOS Simulator (arm64, x86_64), macOS (arm64, x86_64).
#
# Needs Go (https://go.dev/dl or `brew install go`) and Xcode's command line tools.
# You only need to run this if you change the bridge (wireguard-go-bridge/),
# bump wireguard-go, or want to rebuild the committed binary yourself.
#
# Based on wireguard-apple's Sources/WireGuardKitGo/Makefile (MIT), including
# its Go runtime patch: on Apple platforms the runtime's monotonic clock is
# switched from mach_absolute_time to mach_continuous_time so that WireGuard's
# timers keep counting while the device sleeps (otherwise handshakes stall
# after the phone wakes up).
#
# Usage: scripts/build-wireguard-go.sh [--clean]

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BRIDGE="$ROOT/Packages/WireGuardKit/wireguard-go-bridge"
OUT="$ROOT/Packages/WireGuardKit/Frameworks/WireGuardKitGo.xcframework"
WORK="$ROOT/.build/wireguard-go"

IOS_MIN="16.0"
MACOS_MIN="13.0"

export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:/usr/local/go/bin"

if [[ "${1:-}" == "--clean" ]]; then
  rm -rf "$WORK"
fi

if ! command -v go >/dev/null 2>&1; then
  echo "error: Go is required to build WireGuardKitGo. Install it from https://go.dev/dl or with: brew install go" >&2
  exit 1
fi
echo "Using $(go version)"

# 1. A private, patched copy of GOROOT (the real one is never modified).
REAL_GOROOT="$(go env GOROOT)"
export GOROOT="$WORK/goroot"
if [[ ! -f "$GOROOT/.prepared" ]] || [[ "$(cat "$GOROOT/.prepared")" != "$(go version)" ]]; then
  echo "Preparing patched GOROOT in $GOROOT"
  mkdir -p "$GOROOT"
  rsync -a --delete --exclude=pkg/obj/go-build "$REAL_GOROOT/" "$GOROOT/"
  chmod -R u+w "$GOROOT/src/runtime"
  sed -i '' 's#libc_mach_absolute_time mach_absolute_time "/usr/lib#libc_mach_continuous_time mach_continuous_time "/usr/lib#' \
    "$GOROOT/src/runtime/sys_darwin.go"
  sed -i '' 's#libc_mach_absolute_time(SB)#libc_mach_continuous_time(SB)#' \
    "$GOROOT/src/runtime/sys_darwin_amd64.s" "$GOROOT/src/runtime/sys_darwin_arm64.s"
  if ! grep -q libc_mach_continuous_time "$GOROOT/src/runtime/sys_darwin.go"; then
    echo "error: could not apply the mach_continuous_time patch to this Go version ($(go version))." >&2
    exit 1
  fi
  go version > "$GOROOT/.prepared"
fi

export GOFLAGS="${GOFLAGS:--modcacherw}"
export CGO_ENABLED=1
export CC="$(xcrun --find clang)"

# build_arch <sdk> <goos> <arch> <clang min-version flag>
build_arch() {
  local sdk="$1" goos="$2" arch="$3" minflag="$4"
  local sdkpath goarch out
  sdkpath="$(xcrun --sdk "$sdk" --show-sdk-path)"
  goarch="$arch"; [[ "$arch" == "x86_64" ]] && goarch="amd64"
  out="$WORK/$sdk/libwg-go-$arch.a"
  mkdir -p "$WORK/$sdk"
  echo "Building $sdk $arch"
  (
    cd "$BRIDGE"
    CGO_CFLAGS="-isysroot $sdkpath -arch $arch $minflag" \
    CGO_LDFLAGS="-isysroot $sdkpath -arch $arch $minflag" \
    GOOS="$goos" GOARCH="$goarch" \
      go build -ldflags=-w -trimpath -buildmode c-archive -o "$out"
  )
  rm -f "${out%.a}.h"
}

# build_platform <sdk> <goos> <minflag> <archs...>
build_platform() {
  local sdk="$1" goos="$2" minflag="$3"; shift 3
  local libs=()
  for arch in "$@"; do
    build_arch "$sdk" "$goos" "$arch" "$minflag"
    libs+=("$WORK/$sdk/libwg-go-$arch.a")
  done
  mkdir -p "$WORK/lib/$sdk"
  lipo -create -output "$WORK/lib/$sdk/libwg-go.a" "${libs[@]}"
  # Smaller archives: drop local symbols and debug info.
  strip -S -x "$WORK/lib/$sdk/libwg-go.a" 2>/dev/null || true
}

build_platform iphoneos        ios    "-mios-version-min=$IOS_MIN"           arm64
build_platform iphonesimulator ios    "-mios-simulator-version-min=$IOS_MIN" arm64 x86_64
build_platform macosx          darwin "-mmacosx-version-min=$MACOS_MIN"      arm64 x86_64

# Headers go in a subfolder named after the module so they never collide with
# another xcframework's module.modulemap in the build products' include dir.
HEADERS="$WORK/headers"
rm -rf "$HEADERS"
mkdir -p "$HEADERS/WireGuardKitGo"
cp "$BRIDGE/wireguard.h" "$HEADERS/WireGuardKitGo/"
cat > "$HEADERS/WireGuardKitGo/module.modulemap" <<'EOF'
module WireGuardKitGo {
    header "wireguard.h"
    export *
}
EOF

rm -rf "$OUT"
mkdir -p "$(dirname "$OUT")"
xcodebuild -create-xcframework \
  -library "$WORK/lib/iphoneos/libwg-go.a"        -headers "$HEADERS" \
  -library "$WORK/lib/iphonesimulator/libwg-go.a" -headers "$HEADERS" \
  -library "$WORK/lib/macosx/libwg-go.a"          -headers "$HEADERS" \
  -output "$OUT"

# Record what it was built from, for anyone checking the committed binary.
{
  echo "Built by scripts/build-wireguard-go.sh"
  echo "$(go version)"
  grep 'golang.zx2c4.com/wireguard ' "$BRIDGE/go.mod" | sed 's/^[[:space:]]*/wireguard-go: /'
  echo "iOS min: $IOS_MIN, macOS min: $MACOS_MIN"
} > "$OUT/../WireGuardKitGo.BUILDINFO"

echo "Done: $OUT"
du -sh "$OUT"
