# Native apps

Copied from commit `a7e9769d` of avias8/harmony-ng (23 December 2026), with the Watch and Vision Pro
fixes from its commit `709a5c9f`. The earlier history is in that repository.

These are not official releases yet, and there are no official downloads.

| App | Folder |
| --- | --- |
| Setup and Companion for Windows, macOS and Linux | [app/desktop](../app/desktop) |
| iPhone and iPad, with the Watch app | [app/gpui-ios](../app/gpui-ios), [app/watchos](../app/watchos) |
| macOS menu bar, Apple TV, Vision Pro | [app/macos-companion](../app/macos-companion), [app/tvos](../app/tvos), [app/visionos](../app/visionos) |
| Android and Quest | [app/gpui-android](../app/gpui-android) |
| Shared code | [app/apple-shared](../app/apple-shared), [app/device-library](../app/device-library), [app/input-editor](../app/input-editor) |

## The core

The Rust apps use four shared packages, pinned by commit in every `Cargo.toml`:

- `hng-plugins` comes from the official core repository, at `4a3b8837`, in all four Rust app
  workspaces (desktop, Android, iPhone and the input editor).
- `hng-core`, `hng-remotes` and `hng-hub-account` come from the fork, at `e2435111`. It is `a7e9769d`
  with only the backup notes and checksums added to `hng-core`. The desktop and Android lockfiles
  still carry the fork's `hng-plugins` transitively through `hng-core` until `hng-core` moves, but
  all app plugin catalog code calls the official `hng-plugins` directly.

No firmware step is implemented here.
[support/core/source.json](../support/core/source.json) lists the few files copied from the core and
their Git blob IDs. To move a pin, change every manifest and lockfile together, copy those files
again and run the checks.

Some guides, workflows and download pages that the app READMEs name are not in this repository yet.
They are named without a link.

## Still to do

- **Core:** all four packages are in the official core repository, but the apps still need the fork's
  `hng-core`. Android passes `hng-remotes` and `hng-plugins` types to `hng-core`, so there they move
  together with it. The official `hng-remotes` also pairs a PS3 remote with
  `/api/bt-classic-input`, which older Hub bundles did not have (Setup now bundles official `4.1.3`).
- **Downloads:** Hub and touchscreen firmware and OTA keys now come from official `Harmony-NG/harmony-ng`
  releases; plugin catalog cleanup is next.
- **Pictures:** the Harmony pictures are [stand-ins](../app/gpui-ios/README.md#product-images) until
  licensed ones are available.
- **Windows driver:** `support/core/rndis` includes `rndis.inf` (Acer/FIH) and `RNDIS.cat`
  (Microsoft WHQL-signed, no `.sys` binaries) as a third-party artifact excluded from MIT and
  Apache-2.0, matching the core repository, so Windows 10/11 Setup works out of the box. See
  [support/core/rndis/README.md](../support/core/rndis/README.md).
- **Automation:** pull requests are checked (see below), but there are no release workflows here yet.
- **Formatting and lint:** most of the Rust code does not pass `cargo fmt --check` yet, so GitHub does
  not check it. Clippy only runs on the packages that pass it.

## Checks

GitHub runs these on a pull request, each only when files it depends on change:

| Workflow | What it checks |
| --- | --- |
| [Repository](../.github/workflows/repository.yml) | The Python tests, on every pull request |
| [Desktop](../.github/workflows/desktop.yml) | Setup and Companion tests on Linux, macOS and Windows |
| [Android](../.github/workflows/android.yml) | The Android library, `hng-handset` and the input editor, on Linux. No APK is built |
| [iPhone and iPad](../.github/workflows/ios.yml) | The app's tests, and an unsigned archive with the Watch app |
| [Apple apps](../.github/workflows/apple.yml) | The Swift packages, and unsigned Apple TV, Vision Pro and Watch builds |

Nothing is signed or offered for download. The simulator UI tests are not run.

To run them by hand, use Python 3.11 or newer with `cryptography`, and Rust 1.100.0:

```sh
python3 tests/test_repository.py
python3 app/desktop/scripts/test_package_setup.py
python3 app/desktop/scripts/test_windows_release.py
cargo test --locked --manifest-path app/input-editor/Cargo.toml
cargo test --locked --manifest-path app/desktop/Cargo.toml --features companion --bins
cargo test --locked --manifest-path app/gpui-android/Cargo.toml
cargo test --locked --manifest-path app/gpui-android/Cargo.toml -p hng-handset
```

One known problem: `pins_match_the_desktop_release` in `hng-handset` fails. The desktop Setup now has
official touchscreen firmware 4.1.3 (`v4-time64`), and the Android app still expects 4.0.2 (`v4`) until its files are reviewed.

On an Apple silicon Mac, `scripts/check-mac.sh` also builds the Apple apps without signing and runs
their tests that need no simulator.
