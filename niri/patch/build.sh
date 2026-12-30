#!/bin/sh
# Builds niri with cu29's changes (minimizing, carrying, dragging by the title bar), inside a container, so no compiler is
# installed on this computer. Result: ~/.local/lib/cu29/niri
# Usage: build.sh /path/to/niri-source (already patched with cu29-niri.patch)
set -e
src=$1; mkdir -p ~/.local/lib/cu29
nice -n 15 podman run --rm --memory 6g -v "$src":/src:Z -w /src registry.fedoraproject.org/fedora:45 sh -c '
  dnf -q -y install cargo gcc clang pkgconf-pkg-config mesa-libgbm-devel mesa-libEGL-devel wayland-devel \
    libinput-devel libdisplay-info-devel libseat-devel systemd-devel libxkbcommon-devel pipewire-devel \
    pango-devel cairo-gobject-devel pixman-devel dbus-devel >/dev/null
  NIRI_BUILD_COMMIT=cu29 CARGO_PROFILE_RELEASE_DEBUG=false cargo build --release --locked -j 5'
install -m 755 "$src/target/release/niri" ~/.local/lib/cu29/niri
~/.local/lib/cu29/niri --version
echo "Now run install.py again: it makes the login use this one."
