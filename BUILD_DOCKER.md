# Building Filament for Android with Docker

This guide explains how to build Filament Android libraries using Docker for a reproducible, isolated build environment.

## Quick Start

```bash
# 1. Build the Docker image (first time only, takes ~10-15 minutes)
./docker-build.sh build-image

# 2. Build debug libraries for common ABIs
./docker-build.sh build-debug

# 3. Find your libraries
ls out/android-debug/filament/lib/
```

That's it! Your debug Android libraries are ready to use.

## Prerequisites

- **Docker** installed and running
- **Disk space:** ~15GB (5GB for image, 10GB for builds)
- **Linux x86_64** host machine (tested on Ubuntu)
- **Internet connection** for first-time Docker image build

## What's Included in the Docker Image

The Docker image (`filament-android-builder`) contains:

- **Base:** Ubuntu 24.04
- **Compiler:** Clang 16 (set as default)
- **Build system:** CMake 3.22.1, Ninja 1.10.2
- **Java:** OpenJDK 17 (required for Gradle)
- **Android SDK:** Command-line tools with platform 34
- **Android NDK:** 27.0.11718014 (exact version required by Filament)
- **Libraries:** OpenGL, X11 development headers

This matches the CI environment exactly.

## Commands

### Build Docker Image

```bash
./docker-build.sh build-image
```

**When to run:**
- First time setup
- After updating Dockerfile
- If image becomes corrupted

**Build time:** 10-15 minutes (downloads ~3GB)

### Build Debug Libraries

```bash
# Default ABIs (arm64-v8a, armeabi-v7a, x86_64)
./docker-build.sh build-debug

# Specific ABI only (faster)
./docker-build.sh build-debug --abi arm64-v8a

# All ABIs including 32-bit x86
./docker-build.sh build-debug --abi all

# Multiple specific ABIs
./docker-build.sh build-debug --abi arm64-v8a,armeabi-v7a
```

**Build time:**
- Single ABI: 10-15 minutes
- Default (3 ABIs): 30-40 minutes
- All ABIs (4): 40-50 minutes

**Output location:** `out/android-debug/filament/`

### Build Release Libraries

```bash
./docker-build.sh build-release --abi arm64-v8a
```

**Output location:** `out/android-release/filament/`

### Build Both Debug and Release

```bash
./docker-build.sh build-both --abi arm64-v8a
```

### Build with Archives

```bash
./docker-build.sh build-debug --abi arm64-v8a --archive
```

Creates `.tgz` archives in `out/` directory.

### Build Sample APKs

```bash
./docker-build.sh build-debug --samples
```

Builds sample Android applications as APKs.

### Interactive Shell

```bash
./docker-build.sh shell
```

Opens a bash shell inside the Docker container. Useful for:
- Running custom build commands
- Debugging build issues
- Exploring the build environment

Inside the shell, you can run build commands directly:
```bash
# Inside container
./build.sh -p android -q arm64-v8a debug
```

Exit with `exit` or Ctrl+D.

### Clean Build Outputs

```bash
./docker-build.sh clean
```

Removes the entire `out/` directory. Useful for:
- Freeing disk space
- Starting fresh after build errors
- Testing full rebuild

## Output Structure

After a successful build:

```
out/
├── cmake-android-debug-aarch64/    # CMake build files (intermediate)
├── cmake-android-debug-arm7/
├── cmake-android-debug-x86_64/
├── android-debug/
│   └── filament/
│       ├── lib/
│       │   ├── arm64-v8a/          # ARM 64-bit libraries (.so files)
│       │   │   ├── libfilament.so
│       │   │   ├── libbackend.so
│       │   │   ├── libfilabridge.so
│       │   │   ├── libfilaflat.so
│       │   │   ├── libutils.so
│       │   │   └── ...
│       │   ├── armeabi-v7a/        # ARM 32-bit libraries
│       │   ├── x86_64/             # Intel 64-bit (emulator)
│       │   └── x86/                # Intel 32-bit (emulator)
│       └── include/                # C++ header files
│           └── filament/
│               ├── Engine.h
│               ├── View.h
│               ├── RenderTarget.h
│               └── ...
└── filament-android-debug.aar      # Android library (after Gradle build)
```

## Understanding Debug vs Release Builds

### Debug Builds

**Enabled:**
- All assertions (`assert_invariant`)
- FBO completeness checking (`CHECK_GL_FRAMEBUFFER_STATUS`)
- Full debug symbols
- Stack protection
- RTTI (Run-Time Type Information)

**Characteristics:**
- **Binary size:** 3-5x larger than release
- **Performance:** Slower due to assertions and no optimizations
- **Debugging:** Full symbol information for GDB/LLDB
- **Error detection:** Catches OpenGL errors and invalid state

**Use debug builds when:**
- Investigating rendering issues (like your RenderTarget problem)
- Developing new features
- Tracking down crashes or corruption
- You need detailed error messages

### Release Builds

**Enabled:**
- Link-time optimization
- Symbol stripping
- Aggressive optimizations

**Disabled:**
- Assertions (NDEBUG defined)
- FBO validation
- Debug symbols

**Use release builds for:**
- Production applications
- Performance testing
- Final APK size optimization

## Debugging Your RenderTarget Issue

Since you're experiencing rendering problems with RenderTarget creation, here's how to use debug builds:

### 1. Build Debug Libraries

```bash
./docker-build.sh build-debug --abi arm64-v8a
```

### 2. Check for FBO Errors

Debug builds enable `CHECK_GL_FRAMEBUFFER_STATUS`, which logs errors like:

```
OpenGL framebuffer error 0x8cd6 (GL_FRAMEBUFFER_INCOMPLETE_ATTACHMENT)
```

### 3. Common RenderTarget Issues Caught by Debug Builds

**Missing usage flags:**
```kotlin
// This will FAIL in debug with assertion error
val texture = Texture.Builder()
    .width(1024).height(1024)
    .format(Texture.InternalFormat.RGBA8)
    .build(engine)  // Missing .usage(Texture.Usage.COLOR_ATTACHMENT)

val rt = RenderTarget.Builder()
    .texture(RenderTarget.AttachmentPoint.COLOR, texture)
    .build(engine)  // Assertion failure here
```

**Dimension mismatch:**
```kotlin
// Debug catches this - attachments must have same dimensions
val colorTexture = Texture.Builder().width(1024).height(1024).build(engine)
val depthTexture = Texture.Builder().width(512).height(512).build(engine)
// Fails during RenderTarget.Builder.build()
```

**Invalid format:**
```kotlin
// Some formats aren't FBO-attachable
// Debug build logs: GL_FRAMEBUFFER_UNSUPPORTED
```

### 4. Enable Android Logging

When running your app with debug libraries, check logcat for OpenGL errors:

```bash
adb logcat | grep -E "(Filament|OpenGL|framebuffer)"
```

Look for:
- "OpenGL framebuffer error"
- "Texture usage must contain"
- "CHECK_GL_FRAMEBUFFER_STATUS"

## Advanced Usage

### Custom Build Flags

Edit `docker-build.sh` and modify the `build_cmd` construction to add custom flags:

```bash
# Example: Build with LTO enabled
build_cmd="$build_cmd -DFILAMENT_ENABLE_LTO=ON"
```

### Building AAR Files

After building native libraries, build Android AARs:

```bash
./docker-build.sh shell

# Inside container
cd android
./gradlew \
    -Pcom.google.android.filament.dist-dir=../out/android-debug/filament \
    :filament-android:assembleDebug
```

Output: `android/filament-android/build/outputs/aar/filament-android-debug.aar`

### Incremental Builds

Docker runs mount your source directory, so builds are incremental:
- First build: Full compilation (~30 minutes)
- Subsequent builds: Only changed files (~2-5 minutes)

### Cleaning Specific Targets

```bash
./docker-build.sh shell

# Inside container
./build.sh -p android -c debug  # Clean debug builds only
```

## Troubleshooting

### "Docker image not found"

**Solution:** Run `./docker-build.sh build-image` first.

### "Permission denied" Errors

The script runs Docker with `-u $(id -u):$(id -g)` to match your host user. If you get permission errors:

```bash
# Check ownership of out/ directory
ls -la out/

# Fix ownership if needed
sudo chown -R $(id -u):$(id -g) out/
```

### "No space left on device"

Docker images and builds consume significant space:
- Docker image: ~5GB
- Build output: ~10GB per configuration

**Solutions:**
```bash
# Clean build outputs
./docker-build.sh clean

# Clean Docker cache
docker system prune -a

# Build single ABI only
./docker-build.sh build-debug --abi arm64-v8a
```

### Build Fails with CMake Errors

**Check CMake version inside container:**
```bash
./docker-build.sh shell
cmake --version  # Should be 3.22.1 or higher
```

If version is wrong, rebuild Docker image:
```bash
docker rmi filament-android-builder
./docker-build.sh build-image
```

### "Java version mismatch"

The Dockerfile installs Java 17. If build fails with Java errors:

```bash
./docker-build.sh shell
java -version  # Should show "17.x.x"
```

### Android SDK License Not Accepted

Already handled by Dockerfile (`yes | sdkmanager --licenses`), but if you see license errors:

```bash
./docker-build.sh shell
${ANDROID_HOME}/cmdline-tools/latest/bin/sdkmanager --licenses
```

## Performance Tips

### Faster Builds

1. **Build single ABI:** `--abi arm64-v8a` instead of default 3 ABIs
2. **Use SSD:** Docker and builds are I/O intensive
3. **Allocate more CPU:** Edit `docker run` to add `--cpus=8`
4. **Incremental builds:** Don't run `clean` unless necessary

### Reduce Disk Usage

1. **Build debug OR release:** Not both
2. **Clean between configurations:** `./docker-build.sh clean`
3. **Use specific ABIs:** Avoid `--abi all`
4. **Exclude samples:** Don't use `--samples` unless needed

## Comparison: Docker vs Native Build

| Aspect | Docker Build | Native Build |
|--------|--------------|--------------|
| Setup time | 10-15 min (image build) | 5-10 min (apt install) |
| Build speed | Slightly slower (I/O) | Fastest |
| Reproducibility | Excellent (isolated) | Good (if deps match) |
| Disk space | ~15GB | ~5GB |
| Clean environment | Yes (container) | No (host system) |
| CI matching | Perfect (Ubuntu 24.04) | Depends on host OS |
| Multi-platform | Same image works everywhere | Must install deps per host |

**Use Docker when:**
- You want reproducible builds
- Host system is not Ubuntu 24.04
- You don't want to modify host system
- You're building on multiple machines

**Use native build when:**
- You're on Ubuntu 24.04
- You want maximum performance
- You're comfortable installing system packages
- Disk space is limited

## Integration with Your Workflow

### Using Debug Libraries in Android Studio

1. Build debug libraries:
   ```bash
   ./docker-build.sh build-debug --abi arm64-v8a
   ```

2. Copy to your Android project:
   ```bash
   cp -r out/android-debug/filament/lib/arm64-v8a/* \
       /path/to/your/app/src/main/jniLibs/arm64-v8a/
   ```

3. Rebuild your APK in Android Studio

4. Deploy and check logcat for OpenGL errors

### Continuous Integration

Add to your CI pipeline:

```yaml
# .github/workflows/android-debug.yml
- name: Build Filament Debug
  run: |
    ./docker-build.sh build-image
    ./docker-build.sh build-debug --abi arm64-v8a

- name: Upload Artifacts
  uses: actions/upload-artifact@v3
  with:
    name: filament-android-debug
    path: out/android-debug/
```

## Next Steps

1. **Build debug libraries** to catch FBO validation errors
2. **Check logcat** when running your app with debug libraries
3. **Verify texture usage flags** in your Kotlin code
4. **Test with single-sample (no MSAA)** to isolate sidecar issues
5. **Compare with samples** in `samples/rendertarget.cpp`

## Support

For Filament build issues:
- [Filament Documentation](https://google.github.io/filament/)
- [GitHub Issues](https://github.com/google/filament/issues)
- [Build Guide](BUILDING.md) - Native build instructions

For Docker-specific issues:
- Check `docker logs` for container errors
- Verify Docker version: `docker --version` (20.10+ recommended)
- Review this document's Troubleshooting section
