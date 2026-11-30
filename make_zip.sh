#!/bin/bash
# Lives in <oss-kernel>/anykernel/. Builds the kernel (Bazel), then packs the
# Image into an AnyKernel3 zip saved right here, next to this script.
#
#   ./make_zip.sh                      build + zip
#   SKIP_BUILD=1 ./make_zip.sh         zip the last build only
#   IMAGE=/path/to/Image ./make_zip.sh use a specific image
#   KERNEL_SRC=/path/to/kernel-6.6.143 ./make_zip.sh   read version from another tree
set -e

AK_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "$AK_DIR/.." && pwd)
KERNEL_SRC="${KERNEL_SRC:-$ROOT/kernel-6.6}"
PREFIX="EronXCore-OSS-Kernel"
TIME=$(date "+%Y%m%d-%H%M%S")
BUILD_START=$(date +%s)

[ -f "$KERNEL_SRC/Makefile" ] || { echo "Error: $KERNEL_SRC/Makefile not found"; exit 1; }
[ -x "$ROOT/build_mgk_64_k66.sh" ] || { echo "Error: $ROOT/build_mgk_64_k66.sh not found/executable"; exit 1; }
[ -f "$AK_DIR/anykernel.sh" ] || { echo "Error: $AK_DIR/anykernel.sh not found"; exit 1; }

# Version comes from the kernel Makefile, so the zip name follows it
mk() { sed -n "s/^$1[[:space:]]*=[[:space:]]*//p" "$KERNEL_SRC/Makefile" | head -n1; }
VERSION="$(mk VERSION).$(mk PATCHLEVEL).$(mk SUBLEVEL)"
case "$VERSION" in
    *[!0-9.]*|.*|*..*|*.) echo "Error: could not read a version from $KERNEL_SRC/Makefile (got '$VERSION')"; exit 1;;
esac
NAME="$PREFIX-$VERSION"
echo "Kernel version: $VERSION  ->  $NAME-$TIME.zip"

# 1. Build (build script runs from the oss-kernel root)
if [ -z "$SKIP_BUILD" ]; then
    (cd "$ROOT" && ./build_mgk_64_k66.sh 2>&1 | tee out-build.log)
    if grep -q "Build did NOT complete successfully" "$ROOT/out-build.log"; then
        echo "Build failed! Check $ROOT/out-build.log"
        exit 1
    fi
fi

# 2. Find the kernel image
if [ -z "$IMAGE" ]; then
    for n in Image.gz-dtb Image.gz Image; do
        IMAGE=$(find -L "$ROOT/bazel-bin" -maxdepth 6 -path '*kernel_aarch64*' -name "$n" -type f 2>/dev/null | head -n1)
        [ -n "$IMAGE" ] && break
    done
fi
[ -n "$IMAGE" ] && [ -f "$IMAGE" ] || {
    echo "Kernel image not found. Run: IMAGE=/path/to/Image ./make_zip.sh"
    exit 1
}
echo "Using image: $IMAGE"

# 3. Pack: copy the flasher files (not old zips, this script or git data) to a temp dir
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
(cd "$AK_DIR" && tar --exclude='./.git' --exclude='./*.zip' --exclude='./make_zip.sh' \
    --exclude='./README.md' --exclude='./.gitignore' -cf - .) | (cd "$TMP" && tar -xf -)
cp -v "$IMAGE" "$TMP/"

find "$AK_DIR" -maxdepth 1 -type f -name "$NAME-*.zip" -exec rm -v {} \;
ZIP_NAME="$NAME-$TIME.zip"
(cd "$TMP" && zip -r9 "$AK_DIR/$ZIP_NAME" ./*)

# keep zips out of the git repo
grep -qxF '*.zip' "$AK_DIR/.gitignore" 2>/dev/null || echo '*.zip' >> "$AK_DIR/.gitignore"

DIFF=$(( $(date +%s) - BUILD_START ))
echo -e "\n=========================================="
echo "Done in $((DIFF / 60))m $((DIFF % 60))s"
echo "Final zip: $AK_DIR/$ZIP_NAME"
echo "Zip size: $(du -h "$AK_DIR/$ZIP_NAME" | cut -f1)"
echo "=========================================="
