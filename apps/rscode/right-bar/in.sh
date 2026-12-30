#!/bin/sh
# Runs a command in RSCode's build container, on the source in ../src. Gentle: low priority, 4 of 8 threads, 6 GB.
d=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$d/target" "$d/cargo" "$d/zig"
exec nice -n 15 ionice -c 3 podman run --rm --security-opt label=disable --memory 6g --memory-swap 16g --cpus 5 \
  -v "$d/src:/src" -v "$d/vscode:/vscode:ro" -v "$d/target:/target" -v "$d/cargo:/cargo" -v "$d/zig:/zig" \
  -e CARGO_HOME=/cargo -e CARGO_TARGET_DIR=/target -e ZIG_GLOBAL_CACHE_DIR=/zig -e VSCODE_SRC=/vscode -e CARGO_BUILD_JOBS=4 \
  -e CARGO_PROFILE_RELEASE_LTO=off -e CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16 -e CARGO_PROFILE_RELEASE_DEBUG=false -e CARGO_INCREMENTAL=0 -e "RUSTFLAGS=-C link-arg=-Wl,--disable-new-dtags,-rpath,\$ORIGIN/lib" \
  -w /src/native cu29-rscode "$@"
