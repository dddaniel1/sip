#!/usr/bin/env bash
# Bundle libc++_shared.so into the Android APK produced by `nsh package --target android`.
#
# whisper-rs-sys links with `-lc++_shared`, but `nsh package` does not copy the NDK's
# libc++_shared.so into jniLibs, so the app crashes at launch with
# `UnsatisfiedLinkError: dlopen failed: library "libc++_shared.so" not found`.
# This script adds the library from the NDK sysroot, re-aligns and re-signs the APK
# (debug keystore unless KEYSTORE/KEY_ALIAS/KS_PASS/KEY_PASS are provided).
#
# Usage: scripts/patch-android-apk.sh [path/to/Sip.apk]
set -euo pipefail

APK="${1:-.nsh/out/Sip.apk}"
[[ -f "$APK" ]] || { echo "APK not found: $APK" >&2; exit 1; }

SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"
NDK="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-$HOME/Library/Android/sdk/ndk/27.1.12297006}}"
BUILD_TOOLS="${BUILD_TOOLS:-$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1)}"
[[ -d "$BUILD_TOOLS" ]] || { echo "Android build-tools not found under $SDK/build-tools" >&2; exit 1; }

ABIS="$(unzip -Z1 "$APK" | sed -n 's#^lib/\([^/]*\)/.*#\1#p' | sort -u)"
[[ -n "$ABIS" ]] || { echo "No native libs in $APK" >&2; exit 1; }

DIR="$(mktemp -d)"
trap 'rm -rf "$DIR"' EXIT
cp "$APK" "$DIR/unsigned.apk"

# Drop the old signature before repacking.
zip -q -d "$DIR/unsigned.apk" 'META-INF/*' >/dev/null 2>&1 || true

for abi in $ABIS; do
  case "$abi" in
    arm64-v8a) triple=aarch64-linux-android ;;
    armeabi-v7a) triple=arm-linux-androideabi ;;
    x86_64) triple=x86_64-linux-android ;;
    *) continue ;;
  esac
  lib="$NDK/toolchains/llvm/prebuilt/darwin-x86_64/sysroot/usr/lib/$triple/libc++_shared.so"
  [[ -f "$lib" ]] || { echo "libc++_shared.so not found for $abi: $lib" >&2; exit 1; }
  mkdir -p "$DIR/lib/$abi"
  cp "$lib" "$DIR/lib/$abi/libc++_shared.so"
  (cd "$DIR" && zip -q -u unsigned.apk "lib/$abi/libc++_shared.so")
done

"$BUILD_TOOLS/zipalign" -f 4 "$DIR/unsigned.apk" "$DIR/aligned.apk"

KS="${KEYSTORE:-$HOME/.android/debug.keystore}"
KS_PASS="${KS_PASS:-android}"
KEY_PASS="${KEY_PASS:-android}"
KEY_ALIAS="${KEY_ALIAS:-androiddebugkey}"

"$BUILD_TOOLS/apksigner" sign \
  --ks "$KS" --ks-pass "pass:$KS_PASS" --key-pass "pass:$KEY_PASS" --ks-key-alias "$KEY_ALIAS" \
  --out "$DIR/signed.apk" "$DIR/aligned.apk"

mv "$DIR/signed.apk" "$APK"
echo "✓ Bundled libc++_shared.so ($ABIS) and re-signed $APK"
