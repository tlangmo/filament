#!/bin/bash

# Filament Android Docker Build Helper Script
# This script simplifies building Filament for Android using Docker

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
DOCKER_IMAGE="filament-android-builder"
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Print colored message
print_msg() {
    local color=$1
    shift
    echo -e "${color}$@${NC}"
}

# Print usage information
usage() {
    cat << EOF
Filament Android Docker Build Helper

Usage: $0 <command> [options]

Commands:
    build-image         Build the Docker image (required first step)
    build-debug         Build debug libraries for Android
    build-release       Build release libraries for Android
    build-both          Build both debug and release
    shell               Open interactive shell in container
    clean               Clean build outputs
    help                Show this help message

Options:
    --abi <abi>         Specify ABI(s): arm64-v8a, armeabi-v7a, x86_64, x86, all
                        Multiple ABIs: --abi arm64-v8a,armeabi-v7a
                        Default: arm64-v8a,armeabi-v7a,x86_64
    --archive           Create .tgz archives of build output
    --samples           Build sample APKs

Examples:
    # First time setup
    $0 build-image

    # Build debug libraries for arm64-v8a only
    $0 build-debug --abi arm64-v8a

    # Build both debug and release for all ABIs
    $0 build-both --abi all

    # Interactive development
    $0 shell

    # Clean all build outputs
    $0 clean

Build outputs will be in: ${SCRIPT_DIR}/out/
EOF
}

# Build the Docker image
build_docker_image() {
    print_msg "$BLUE" "Building Docker image: ${DOCKER_IMAGE}"
    print_msg "$YELLOW" "This may take 10-15 minutes on first run..."

    docker build -t "${DOCKER_IMAGE}" "${SCRIPT_DIR}"

    print_msg "$GREEN" "✓ Docker image built successfully!"
    print_msg "$BLUE" "You can now run builds with: $0 build-debug"
}

# Run build inside Docker container
run_docker_build() {
    local build_type=$1
    local abi_flag=$2
    local extra_flags=$3

    # Check if Docker image exists
    if ! docker image inspect "${DOCKER_IMAGE}" >/dev/null 2>&1; then
        print_msg "$RED" "Docker image not found!"
        print_msg "$YELLOW" "Please run: $0 build-image"
        exit 1
    fi

    print_msg "$BLUE" "Running ${build_type} build for Android..."
    print_msg "$YELLOW" "ABI(s): ${abi_flag:-arm64-v8a,armeabi-v7a,x86_64}"

    # Construct build command
    local build_cmd="./build.sh -p android -i "

    if [ -n "$abi_flag" ]; then
        build_cmd="$build_cmd -q $abi_flag"
    else
        build_cmd="$build_cmd -q arm64-v8a,armeabi-v7a,x86_64"
    fi

    if [ -n "$extra_flags" ]; then
        build_cmd="$build_cmd $extra_flags"
    fi

    build_cmd="$build_cmd $build_type"

    print_msg "$BLUE" "Build command: $build_cmd"

    # Run build in container
    docker run --rm \
        -v "${SCRIPT_DIR}:/workspace" \
        -w /workspace \
        -u $(id -u):$(id -g) \
        "${DOCKER_IMAGE}" \
        bash -c "$build_cmd"

    print_msg "$GREEN" "✓ Build completed successfully!"
    print_msg "$BLUE" "Output location: ${SCRIPT_DIR}/out/android-${build_type}/"
    ./copy-aars.sh
}

# Open interactive shell
open_shell() {
    if ! docker image inspect "${DOCKER_IMAGE}" >/dev/null 2>&1; then
        print_msg "$RED" "Docker image not found!"
        print_msg "$YELLOW" "Please run: $0 build-image"
        exit 1
    fi

    print_msg "$BLUE" "Opening interactive shell in Docker container..."
    print_msg "$YELLOW" "You can run build.sh commands directly here"
    print_msg "$YELLOW" "Exit with 'exit' or Ctrl+D"

    docker run --rm -it \
        -v "${SCRIPT_DIR}:/workspace" \
        -w /workspace \
        -u $(id -u):$(id -g) \
        "${DOCKER_IMAGE}" \
        /bin/bash
}

# Clean build outputs
clean_build() {
    print_msg "$YELLOW" "Cleaning build outputs..."

    if [ -d "${SCRIPT_DIR}/out" ]; then
        rm -rf "${SCRIPT_DIR}/out"
        print_msg "$GREEN" "✓ Cleaned: ${SCRIPT_DIR}/out/"
    else
        print_msg "$BLUE" "Nothing to clean"
    fi
}

# Parse command line arguments
COMMAND=$1
shift || true

ABI_FLAG=""
EXTRA_FLAGS=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --abi)
            ABI_FLAG="$2"
            shift 2
            ;;
        --archive)
            EXTRA_FLAGS="$EXTRA_FLAGS -a"
            shift
            ;;
        --samples)
            EXTRA_FLAGS="$EXTRA_FLAGS -k all"
            shift
            ;;
        *)
            print_msg "$RED" "Unknown option: $1"
            usage
            exit 1
            ;;
    esac
done

# Execute command
case $COMMAND in
    build-image)
        build_docker_image
        ;;
    build-debug)
        run_docker_build "debug" "$ABI_FLAG" "$EXTRA_FLAGS"
        ;;
    build-release)
        run_docker_build "release" "$ABI_FLAG" "$EXTRA_FLAGS"
        ;;
    build-both)
        run_docker_build "debug release" "$ABI_FLAG" "$EXTRA_FLAGS"
        ;;
    shell)
        open_shell
        ;;
    clean)
        clean_build
        ;;
    help|--help|-h|"")
        usage
        ;;
    *)
        print_msg "$RED" "Unknown command: $COMMAND"
        usage
        exit 1
        ;;
esac
