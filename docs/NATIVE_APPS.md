# Native apps

Imported from [avias8/harmony-ng at e6676485](https://github.com/avias8/harmony-ng/commit/e6676485948fa13d0c79312429eb21b8df7e4fdc),
the source of the [0.61.0 preview](https://github.com/avias8/harmony-ng/releases/tag/harmony-ng-0.61.0-preview.1).
The earlier history is in that repository.

| App | Folder |
| --- | --- |
| Setup and Companion for Windows, macOS and Linux | [app/desktop](../app/desktop) |
| iPhone and iPad, with the Watch app | [app/gpui-ios](../app/gpui-ios), [app/watchos](../app/watchos) |
| macOS menu bar, Apple TV, Vision Pro | [app/macos-companion](../app/macos-companion), [app/tvos](../app/tvos), [app/visionos](../app/visionos) |
| Android and Quest | [app/gpui-android](../app/gpui-android) |
| Shared code | [app/apple-shared](../app/apple-shared), [app/device-library](../app/device-library), [app/input-editor](../app/input-editor) |

## The core

The Rust apps use `hng-core`, `hng-plugins`, `hng-remotes` and `hng-hub-account` from the same fork
commit, pinned in every `Cargo.toml`. No firmware step is implemented here.
[support/core/source.json](../support/core/source.json) lists the few files copied from the core and
their Git blob IDs. To move the pin, change every manifest and lockfile together, copy those files
again and run the checks.

## Still to do

- **Core:** only `hng-core` is in the official core repository. The other three packages have to go
  there, and the pin then moves to a tagged version of it.
- **Downloads:** firmware and plugins still come from the fork, checked with the fork's keys. They
  have to come from the official repositories.
- **Pictures:** the Harmony pictures are [stand-ins](../app/gpui-ios/README.md#product-images) until
  licensed ones are available.
- **Automation:** there are no build or release workflows here yet.

## Checks

Python 3.11 or newer with `cryptography`, and Rust 1.100.0:

```sh
python3 tests/test_repository.py
python3 app/desktop/scripts/test_package_setup.py
python3 app/desktop/scripts/test_windows_release.py
cargo test --locked --manifest-path app/input-editor/Cargo.toml
cargo test --locked --manifest-path app/desktop/Cargo.toml --features companion --bins
cargo test --locked --manifest-path app/gpui-android/Cargo.toml
cargo test --locked --manifest-path app/gpui-android/Cargo.toml -p hng-handset
```

On an Apple silicon Mac, `scripts/check-mac.sh` also builds and tests the Apple apps without signing.
