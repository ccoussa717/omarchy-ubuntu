FROM ubuntu:26.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential ca-certificates curl git pkg-config cmake ninja-build meson \
    dpkg-dev fakeroot file patchelf python3 rsync \
    # Wayland & Hyprland build dependencies
    wayland-protocols libwayland-dev libwayland-egl1 \
    libdrm-dev libgbm-dev libglvnd-dev libgles2-mesa-dev libegl1-mesa-dev \
    libinput-dev libseat-dev libudev-dev libdisplay-info-dev libpixman-1-dev \
    libcairo2-dev libpango1.0-dev libpangocairo-1.0-0 \
    libxkbcommon-dev libxkbcommon-x11-dev libx11-dev libx11-xcb-dev \
    libxcb1-dev libxcb-composite0-dev libxcb-dri3-dev libxcb-errors-dev \
    libxcb-ewmh-dev libxcb-icccm4-dev libxcb-image0-dev libxcb-keysyms1-dev \
    libxcb-present-dev libxcb-render0-dev libxcb-render-util0-dev \
    libxcb-res0-dev libxcb-shm0-dev libxcb-xfixes0-dev libxcb-xinput-dev \
    libxcomposite-dev libxcursor-dev libxfixes-dev libxrender-dev x11proto-dev \
    liblcms2-dev libcanberra-dev libei-dev liblua5.4-dev libmuparser-dev \
    libre2-dev libreadline-dev libsdbus-c++-dev libtomlplusplus-dev uuid-dev \
    libglaze-dev glslang-dev spirv-tools libvulkan-dev vulkan-utility-libraries-dev \
    libmagic-dev libzip-dev libarchive-dev librsvg2-dev libjpeg-turbo8-dev libwebp-dev libjxl-dev \
    libpugixml-dev libspng-dev libiniparser-dev libliftoff-dev \
    # Qt 6 & Quickshell + Omarchy Qt app build dependencies
    qt6-base-dev qt6-base-private-dev qt6-declarative-dev qt6-declarative-private-dev \
    qt6-wayland-dev qt6-wayland-private-dev qt6-svg-dev qt6-shadertools-dev \
    qt6-multimedia-dev qt6-image-formats-plugins \
    libcli11-dev libpipewire-0.3-dev libpam0g-dev libpolkit-gobject-1-dev \
    libjemalloc-dev libdbus-1-dev libpulse-dev libsource-highlight-dev \
    libmpv-dev libepoxy-dev libavcodec-dev libavformat-dev libavutil-dev \
    libswscale-dev libswresample-dev \
    # Rust for ttfx / Rust helpers
    cargo rustc \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /work

RUN apt-get update && apt-get install -y --no-install-recommends \
    libpolkit-agent-1-dev \
    liblayershellqtinterface-dev libdeflate-dev libtesseract-dev \
    extra-cmake-modules libkf6colorscheme-dev libkf6config-dev libkf6iconthemes-dev \
    && rm -rf /var/lib/apt/lists/*
RUN apt-get update && apt-get install -y --no-install-recommends libgif-dev && rm -rf /var/lib/apt/lists/*
RUN apt-get update && apt-get install -y --no-install-recommends libturbojpeg0-dev && rm -rf /var/lib/apt/lists/*
RUN apt-get update && apt-get install -y --no-install-recommends hwdata && rm -rf /var/lib/apt/lists/*
RUN apt-get update && apt-get install -y --no-install-recommends glslang-tools && rm -rf /var/lib/apt/lists/*
RUN apt-get update && apt-get install -y --no-install-recommends libeis-dev && rm -rf /var/lib/apt/lists/*
