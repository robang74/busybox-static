#!/usr/bin/env bash
#
# (c) 2026, Roberto A. Foglietta <roberto.foglietta@gmail.com>, GPLv2
#
set -euo pipefail

OUTPUT_DIR="${1:?Usage: buildmake.sh OUTPUT_DIR SOURCE_ARCHIVE TARGET}"
SOURCE_ARCHIVE="${2:?Usage: buildmake.sh OUTPUT_DIR SOURCE_ARCHIVE TARGET}"
TARGET="${3:?Usage: buildmake.sh OUTPUT_DIR SOURCE_ARCHIVE TARGET}"

case "$TARGET" in
    singlebin|multibins)
        ;;
    *)
        echo "Unknown build target: $TARGET (expected singlebin or multibins)" >&2
        exit 1
        ;;
esac

case "$OUTPUT_DIR" in
    /*) ;;
    *) OUTPUT_DIR="$PWD/$OUTPUT_DIR" ;;
esac

case "$SOURCE_ARCHIVE" in
    /*) ;;
    *) SOURCE_ARCHIVE="$PWD/$SOURCE_ARCHIVE" ;;
esac

if [[ ! -f "$SOURCE_ARCHIVE" ]]; then
    echo "Source archive not found: $SOURCE_ARCHIVE" >&2
    exit 1
fi

mkdir -p "$OUTPUT_DIR/$TARGET"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$WORK_DIR/busybox"

mkdir -p "$WORK_DIR/busybox"
if echo "$SOURCE_ARCHIVE" | grep -qe ".bz$"; then
	opts=xjf
else
	opts=xzf
fi
	tar -$opts "$SOURCE_ARCHIVE" -C "$WORK_DIR/busybox"  --strip-components=1
cd "$WORK_DIR/busybox"

# Move the existing architecture-specific SHA1 sed workaround here verbatim.
# The current repository view truncates that command, so it must be copied
# exactly from the workflow before replacing the inline Docker build.
case "$(uname -m)" in
  x86_64|i386|i486|i586|i686)
    # x86 family: keep SHA-NI path enabled
    ;;
  *)
    # Non-x86 (e.g., aarch64, armv7l, riscv64, ppc64le, s390x): apply guard
    echo "Applying guard for architecture-specific SHA1 sed workaround"
    sed -i "/ENABLE_SHA1_HWACCEL/,/#endif/ { /sha1_process_block64_shaNI/ s/^.*$/\t\t#if defined(__GNUC__) \\&\\& (defined(__i386__) || defined(__x86_64__))\n\t\t|| ctx->process_block == sha1_process_block64_shaNI\n\t\t#endif/; }" libbb/hash_md5_sha.c
    ;;
esac

export CFLAGS="-Os -flto=auto -B/usr/libexec/mold -g0 -pipe -static -w -Wno-error"
export CPPFLAGS="$CFLAGS"
export CXXFLAGS="$CFLAGS"
export LD="$(which mold)"
export LDFLAGS="-static -Wl,--Bstatic,--build-id=none,--no-dynamic-linker,--no-fatal-warnings,--static,--strip-all,-z,noexecstack"

make defconfig
sed -e 's/.*\<CONFIG_STATIC\>.*/CONFIG_STATIC=y/' \
    -e 's/.*\<CONFIG_TC\>.*/# CONFIG_TC is not set/' -i .config

make -j"$(nproc)"

case "$TARGET" in
    singlebin)
        strip --strip-all busybox
        cp -f busybox "$OUTPUT_DIR/singlebin/busybox"
        ;;
    multibins)
        bash make_single_applets.sh || true
        find . -type f -executable -name 'busybox_[A-Z]*' -print0 |
        while IFS= read -r -d '' f; do
            name="$(basename "$f" | sed 's/^busybox_//;s/^bb_//' | tr '[:upper:]_' '[:lower:]-')"
            strip --strip-all "$f" 2>/dev/null || true
            cp -f "$f" "$OUTPUT_DIR/multibins/$name"
        done

        cp -f "$OUTPUT_DIR/multibins/test1" "$OUTPUT_DIR/multibins/["
        cp -f "$OUTPUT_DIR/multibins/test2" "$OUTPUT_DIR/multibins/[["
        ;;
esac

cp -f LICENSE "$OUTPUT_DIR/$TARGET/LICENSE"
