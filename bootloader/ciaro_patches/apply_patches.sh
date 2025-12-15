#!/bin/bash
# Apply patches to ciaro-lang-latest for full bootloader support

CIARO_DIR="/home/michal/Documents/ciaro-lang-latest"
PATCHES_DIR="$(dirname "$0")"

cp "$PATCHES_DIR/bootloader_objects.py" "$CIARO_DIR/src/starkware/cairo/bootloaders/bootloader/objects.py"
cp "$PATCHES_DIR/bootloader_utils.py" "$CIARO_DIR/src/starkware/cairo/bootloaders/bootloader/utils.py"

echo "Patches applied to $CIARO_DIR"
