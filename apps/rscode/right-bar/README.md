# RSCode with a second activity bar, on the right

RSCode 1.151.0.6 with `right-bar.patch`. The bar on the right holds what lives in the secondary side bar.
A click opens it, a second click closes it. Drag icons between the two bars. It follows the left one: hidden with it,
and on the other side when the side bar is moved to the right. Off: `"workbench.secondarySideBar.activityBar": false`.

`install.py --rscode` brings this build ready to use. To make it yourself, in a folder with room for 15 GB:

1. `src/`: the RSCode source, tag v1.151.0.6. In it: `git apply right-bar.patch`. `vscode/`: the VS Code 1.151.0 source.
2. `box/`: `Dockerfile` and `in.sh` from here. `podman build -t cu29-rscode box`
3. `box/in.sh bash -c '/src/port/tools/build/fetch-ghostty-zig-packages && cargo build --release -p app --locked --features storage/bundled-sqlite'`
4. `./install target/release/rscode`. Back to the official one: `./install --undo`

RSCode's updates bring the official version, without the bar, until the patch is built for that version.

The patch changes RSCode (Apache-2.0) and is under the same licence: see `../copper-theme/LICENSE` and `NOTICE`.
Changed: the files under `native/crates/app/src/workbench` named in the patch. New: `right_activity_bar.rs`.
