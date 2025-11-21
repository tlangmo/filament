FROM ubuntu:24.04

# Prevent interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Set up Android SDK and build environment
ENV ANDROID_HOME=/opt/android-sdk
ENV FILAMENT_NDK_VERSION=27.0.11718014
ENV PATH=${PATH}:${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools

# Install system dependencies required for Filament Android builds
RUN apt-get update && apt-get install -y \
    # Compilers and build tools
    clang-16 \
    libc++-16-dev \
    libc++abi-16-dev \
    ninja-build \
    # OpenGL and X11 libraries
    libglu1-mesa-dev \
    libxi-dev \
    libxcomposite-dev \
    libxxf86vm-dev \
    # Java runtime for Gradle
    openjdk-17-jdk \
    # Utilities
    wget \
    unzip \
    git \
    curl \
    python3 \
    python3-pip \
    # Cleanup
    && rm -rf /var/lib/apt/lists/*

# Set clang-16 as default compiler
RUN update-alternatives --install /usr/bin/cc cc /usr/bin/clang-16 100 && \
    update-alternatives --install /usr/bin/c++ c++ /usr/bin/clang++-16 100 && \
    update-alternatives --install /usr/bin/clang clang /usr/bin/clang-16 100 && \
    update-alternatives --install /usr/bin/clang++ clang++ /usr/bin/clang++-16 100

# Install CMake 3.22.1 (minimum required version)
RUN mkdir -p /opt/cmake && \
    cd /opt/cmake && \
    wget -q https://github.com/Kitware/CMake/releases/download/v3.22.1/cmake-3.22.1-Linux-x86_64.sh && \
    chmod +x cmake-3.22.1-Linux-x86_64.sh && \
    ./cmake-3.22.1-Linux-x86_64.sh --skip-license --prefix=/opt/cmake && \
    rm cmake-3.22.1-Linux-x86_64.sh && \
    ln -s /opt/cmake/bin/cmake /usr/local/bin/cmake && \
    ln -s /opt/cmake/bin/ctest /usr/local/bin/ctest && \
    ln -s /opt/cmake/bin/cpack /usr/local/bin/cpack

# Install Android SDK Command Line Tools
RUN mkdir -p ${ANDROID_HOME}/cmdline-tools && \
    cd ${ANDROID_HOME}/cmdline-tools && \
    wget -q https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip && \
    unzip -q commandlinetools-linux-11076708_latest.zip && \
    mv cmdline-tools latest && \
    rm commandlinetools-linux-11076708_latest.zip

# Accept Android SDK licenses and install required components
# - NDK 27.0.11718014 (required for Filament)
# - Android Platform 34 (target SDK)
# - Build Tools 35.0.0 (latest)
RUN yes | ${ANDROID_HOME}/cmdline-tools/latest/bin/sdkmanager --licenses && \
    ${ANDROID_HOME}/cmdline-tools/latest/bin/sdkmanager \
        "ndk;${FILAMENT_NDK_VERSION}" \
        "platforms;android-34" \
        "build-tools;35.0.0"

# Verify installations
RUN echo "=== Build Environment ===" && \
    clang --version && \
    cmake --version && \
    ninja --version && \
    java -version && \
    echo "Android SDK: ${ANDROID_HOME}" && \
    echo "NDK: ${ANDROID_HOME}/ndk/${FILAMENT_NDK_VERSION}"

# Set working directory
WORKDIR /workspace

# Default command opens a shell for interactive builds
CMD ["/bin/bash"]
