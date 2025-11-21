#!/bin/bash

# Copy all Android AAR files to output directory
# Usage: ./copy-aars.sh

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
SOURCE_DIR="${SCRIPT_DIR}/android"
TARGET_DIR="${SCRIPT_DIR}/out/android-debug/filament"

# Print colored message
print_msg() {
    local color=$1
    shift
    echo -e "${color}$@${NC}"
}

print_msg "$BLUE" "Copying Android AAR files..."
print_msg "$YELLOW" "Source: ${SOURCE_DIR}"
print_msg "$YELLOW" "Target: ${TARGET_DIR}"
echo

# Create target directory if it doesn't exist
if [ ! -d "${TARGET_DIR}" ]; then
    print_msg "$YELLOW" "Creating target directory: ${TARGET_DIR}"
    mkdir -p "${TARGET_DIR}"
fi

# Find and copy all debug AAR files
AAR_COUNT=0
TOTAL_SIZE=0

# Search for all debug AAR files
while IFS= read -r aar_file; do
    if [ -f "$aar_file" ]; then
        # Get file name and size
        file_name=$(basename "$aar_file")
        file_size=$(du -h "$aar_file" | cut -f1)

        # Copy to target directory
        cp "$aar_file" "${TARGET_DIR}/"

        print_msg "$GREEN" "✓ Copied: ${file_name} (${file_size})"

        ((AAR_COUNT++))
    fi
done < <(find "${SOURCE_DIR}" -type f -name "*-debug.aar" 2>/dev/null)

# Summary
echo
if [ $AAR_COUNT -eq 0 ]; then
    print_msg "$RED" "No AAR files found!"
    print_msg "$YELLOW" "Make sure you've built the Android libraries first:"
    print_msg "$YELLOW" "  ./build.sh -p android debug"
    exit 1
else
    print_msg "$GREEN" "Successfully copied ${AAR_COUNT} AAR file(s) to:"
    print_msg "$BLUE" "  ${TARGET_DIR}/"
    echo
    print_msg "$BLUE" "Contents:"
    ls -lh "${TARGET_DIR}"/*.aar 2>/dev/null | awk '{print "  " $9 " (" $5 ")"}'
fi
