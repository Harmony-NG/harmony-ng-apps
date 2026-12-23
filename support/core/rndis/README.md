# Windows RNDIS Driver Artifact (Third-Party, Not MIT / Apache-2.0)

This directory contains a third-party Windows WHQL-signed RNDIS setup package copied from the
pinned `harmony-ng` core repository (`support/core/source.json`) so Windows 10 and 11 Setup can bind
touchscreen remotes (`USB\VID_0525&PID_A4A2`) without hitting Device Manager's `ExcludeFromSelect = *`
restriction on built-in RNDIS drivers.

- **`rndis.inf`**: Device setup information file (`Provider = "Acer Incorporated."`, authored by FIH,
  `DriverVer = 01/13/2010,1.0.0.0`). Contains no `.sys` binaries; it references Windows' built-in
  `usb8023.sys` and `rndismp.sys`.
- **`RNDIS.cat`**: Security catalog digitally signed by **Microsoft Windows Hardware Compatibility
  Publisher** (WHQL, valid timestamp from 2010).

## License notice

These files are **not** licensed under this repository's [MIT license](../../../LICENSE) or
[Apache-2.0](../../../LICENSES/Apache-2.0.txt). They are redistributed as-is as unmodified
third-party / WHQL artifacts, matching the core repository. Preserve CRLF line endings in
`rndis.inf` exactly as signed in `RNDIS.cat`.
