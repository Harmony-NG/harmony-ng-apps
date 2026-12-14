# Integrate Harmony-NG Remote for Pebble into Harmony-NG Setup

Work in the active Harmony-NG integration checkout. Inspect the current branch, working tree and applicable instructions first. Preserve concurrent changes. Implement and test the integration, then report the files changed and the verification results.

Use [avias8/harmony-pebble v1.0.0](https://github.com/avias8/harmony-pebble/releases/tag/v1.0.0) or the sibling harmony-pebble checkout as the source of truth. Read INSTALL.md, src/pkjs/index.js and test/phone.test.js there, plus docs/API.md and docs/PLUGIN_LIBRARY.md in Harmony-NG.

## User experience

1. Add a discoverable **Pebble smartwatch** option beside **Connect another app** under Manage Hub → Plugins. Use the existing GPUI styling, narrow layout, keyboard navigation, selected hub and back behavior. Start with app/desktop/src/plugins.rs and connect_app.rs. Use shared wording in app/plugins where appropriate.
2. Explain that the PBW runs on Pebble and uses the paired phone to reach one Harmony-NG 4.x hub on trusted Wi-Fi. Keep it separate from the hub plugin catalog, RF slots and Bluetooth pairing. No hub package, SSH, flash, new service or firmware change is needed.
3. Show the selected hub's supported LAN address and port with Copy, plus short instructions for installing the watchapp and opening its settings in the Pebble mobile app. Support private IPv4 or a .local name, default HTTP port 8089. Explain the cleartext HTTP limitation. Show how to try the offline demo and how to refresh after hub changes.
4. Verify anonymous access to the release before offering a public download. The PBW is Harmony-NG-1.0.0.pbw, SHA-256 470e52acf9640a5342e3b40bab776f3b274bfa4c797996fe7430e828f9c5655e. If the release is private, provide local sideload instructions and omit inaccessible links. Use a Pebble Appstore link only once a real listing is available. Never include the hub address or secrets in an external URL.

## Authentication and compatibility

- The existing app/plugins/src/api.rs create_token helper requests admin. Preserve its existing behavior for other clients. Add a dedicated Pebble action that explicitly requests role user with POST /api/auth/tokens and a default name of Pebble Remote. Only create a token after an explicit click. Validate the returned role. Never fall back to admin.
- Reuse the existing one-time display and explicit Copy flow. Keep the token out of logs, analytics, QR codes, files, URLs and screenshots. Discard the displayed secret on navigation or hub change and ignore late responses from a previous selection. Explain revocation and Forget hub and token. If hub login is disabled, explain the blank-token path without changing authentication settings.
- Verify User access against GET /api/activities, GET /api/devices, GET /api/activity, POST /api/activity, POST /api/poweroff and POST /api/ir-send. The watchapp uses a live tap for named commands. /api/button-press only reports events. Keep activity changes and device commands in the watchapp.

## Acceptance

Add focused tests for the user-role request, response validation, redaction, cancellation, wrong-hub responses, disabled auth, token failures, unavailable downloads and the existing admin flow. Update desktop help and the integration docs. Run the affected shared crate and desktop tests, exercise the simulated Setup UI, and run node test/phone.test.js in the Pebble checkout. Report any unverified physical phone, watch or live hub behavior separately. Do not submit the watchapp to the Appstore or change a live hub during this integration.
