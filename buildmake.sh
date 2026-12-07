#!/usr/bin/env bash
set -euo pipefail

OUTPUT_DIR="${1:?Usage: buildmake.sh OUTPUT_DIR SOURCE_ARCHIVE}"
SOURCE_ARCHIVE="${2:?Usage: buildmake.sh OUTPUT_DIR SOURCE_ARCHIVE}"

if [[ ! -f "$SOURCE_ARCHIVE" ]]; then
    echo "Source archive not found: $SOURCE_ARCHIVE" >&2
    exit 1
fi

mkdir -p "$OUTPUT_DIR/multibins" "$OUTPUT_DIR/singlebin"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

tar -xjf "$SOURCE_ARCHIVE" -C "$WORK_DIR"

# Move the existing architecture-specific SHA1 sed workaround here verbatim.
# The current repository view truncates that command, so it must be copied
# exactly from the workflow before replacing the inline Docker build.
mapfile -t SOURCE_DIRS < <(
    find "$WORK_DIR" -mindepth 1 -maxdepth 1 -type d -print
)
if [[ "${#SOURCE_DIRS[@]}" -ne 1 ]]; then
    echo "Expected exactly one top-level source directory in $SOURCE_ARCHIVE" >&2
    exit 1
fi
cd "${SOURCE_DIRS[0]}"
case "$(uname -m)" in
  x86_64|i386|i486|i586|i686)
    # x86 family: keep SHA-NI path enabled
    ;;
  *)
    # Non-x86 (e.g., aarch64, armv7l, riscv64, ppc64le, s390x): apply guard
    {
      SOURCE_FILE="libbb/hash_md5_sha.c"
      SHA_NI_LINE='|| ctx->process_block == sha1_process_block64_shaNI'
      if ! grep -Fqx "$SHA_NI_LINE" "$SOURCE_FILE"; then
          echo "Expected SHA-NI reference not found in $SOURCE_FILE" >&2
          exit 1
      fi
      sed -i \
          -e '/^[[:space:]]*|| ctx->process_block == sha1_process_block64_shaNI[[:space:]]*$/i\
#if defined(__GNUC__) && (defined(__i386__) || defined(__x86_64__))' \
          -e '/^[[:space:]]*|| ctx->process_block == sha1_process_block64_shaNI[[:space:]]*$/a\
#endif' \
          "$SOURCE_FILE"
    }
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
strip --strip-all busybox
cp -f busybox "$OUTPUT_DIR/singlebin/busybox"

bash make_single_applets.sh || true
find . -type f -executable -name 'busybox_[A-Z]*' -print0 |
while IFS= read -r -d '' f; do
    name="$(basename "$f" | sed 's/^busybox_//;s/^bb_//' | tr '[:upper:]_' '[:lower:]-')"
    strip --strip-all "$f" 2>/dev/null || true
    cp -f "$f" "$OUTPUT_DIR/multibins/$name"
done

cp -f "$OUTPUT_DIR/multibins/test1" "$OUTPUT_DIR/multibins/["
cp -f "$OUTPUT_DIR/multibins/test2" "$OUTPUT_DIR/multibins/[["
cp -f LICENSE "$OUTPUT_DIR/multibins/LICENSE"
cp -f LICENSE "$OUTPUT_DIR/singlebin/LICENSE"
