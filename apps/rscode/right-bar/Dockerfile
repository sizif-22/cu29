FROM docker.io/library/ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive RUSTUP_HOME=/opt/rustup CARGO_HOME=/opt/cargo PATH=/opt/cargo/bin:/usr/local/bin:/usr/bin:/bin
RUN apt-get update -q && apt-get install -y -q --no-install-recommends ca-certificates curl xz-utils git file build-essential pkg-config clang cmake mold \
  libasound2-dev libfontconfig-dev libfreetype-dev libwayland-dev libx11-xcb-dev libxcb1-dev libxkbcommon-x11-dev \
  libssl-dev libzstd-dev libdbus-1-dev libwebkit2gtk-4.1-dev libsecret-1-dev libkrb5-dev libxkbfile-dev && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL -o /tmp/zig.tar.xz https://ziglang.org/download/0.17.1/zig-x86_64-linux-0.17.1.tar.xz \
  && echo "3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a  /tmp/zig.tar.xz" | sha256sum -c - \
  && tar xJf /tmp/zig.tar.xz -C /opt && ln -s /opt/zig-x86_64-linux-0.17.1/zig /usr/local/bin/zig && rm /tmp/zig.tar.xz
RUN curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain 1.100.0 --component rustfmt
