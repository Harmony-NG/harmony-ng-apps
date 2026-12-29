# Harmony-NG apps

Official client apps for [Harmony-NG](https://github.com/Harmony-NG/harmony-ng), the open firmware for Logitech Harmony Hubs and remotes.

> [!WARNING]
> **These apps are in development, and there is no official release yet.** Do not use their Setup on
> your Hub: it does not install the official firmware yet, and the Hub then stops getting official
> updates. This also goes for a Hub that runs the official firmware already. To install or update
> Harmony-NG, use the [official installer](https://github.com/Harmony-NG/harmony-ng/releases).

This repository holds the apps built with [GPUI](https://gpui.rs/) and SwiftUI:

- iPhone and iPad
- Apple Watch, Apple TV and Vision Pro
- macOS, Windows and Linux
- Android
- Pebble

It is one of the two official app projects agreed in [discussion #314](https://github.com/Harmony-NG/harmony-ng/discussions/314). The other one, the Svelte and Tauri app, has its own repository: [harmony-ng-tauri](https://github.com/Harmony-NG/harmony-ng-tauri). Both get an equal place in the main README, and users pick the one that suits them.

[Native apps](docs/NATIVE_APPS.md) says where each app is, how to check it and what is still to do.

## Maintainers

- [avias8](https://github.com/avias8)
- [Triskae](https://github.com/Triskae)

They decide together on technology, design and features for this project.

## How the apps relate to the core

The [core repository](https://github.com/Harmony-NG/harmony-ng) holds the firmware, the Hub WebUI and the install and device tools (`hng-core`, `hng`). The apps build on tagged versions of the core and adapt to its APIs.

- Rooting, flashing, backup and restore go through `hng-core`. Safety rules for those steps belong in the core, with their tests; the apps show its result.
- The apps only offer or link to firmware and plugins from the official Harmony-NG repositories.
- A change the core needs goes to the core repository as its own pull request first.

## Ground rules

These are the shared rules from [discussion #314](https://github.com/Harmony-NG/harmony-ng/discussions/314) for every official app:

1. One implementation for risky work: `hng-core`.
2. Official sources only for firmware and plugins.
3. The Apple apps are published from avias8's Apple Developer account. Two apps on the same platform use different app ids.
4. Open source, with no unlicensed code or assets.
5. The six project languages are the goal, but not a condition for a first release.
6. Official apps are free and are never sold. Donations and sponsoring are fine.
7. At least two maintainers where possible. Anyone who steps down helps hand over what users need to keep getting updates, including store listings.

## License

[MIT](LICENSE). The text fields in [app/gpui-ios/src/text_input.rs](app/gpui-ios/src/text_input.rs)
and [app/desktop/src/text_field.rs](app/desktop/src/text_field.rs) are changed copies of a GPUI
example by Zed Industries, under [Apache-2.0](LICENSES/Apache-2.0.txt).

The Windows RNDIS driver package in [support/core/rndis](support/core/rndis) (`rndis.inf` and
`RNDIS.cat`) is a third-party / Microsoft WHQL-signed artifact (Acer/FIH INF referencing built-in
Windows `usb8023.sys` and `rndismp.sys`, no `.sys` binaries included). It is **not** covered by
the MIT or Apache-2.0 licenses; see [support/core/rndis/README.md](support/core/rndis/README.md).

Logitech, Harmony, and related marks are trademarks of Logitech Europe S.A. Harmony-NG is an independent community project, not affiliated with or endorsed by Logitech.
