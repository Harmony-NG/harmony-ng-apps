#!/bin/bash
# Run on an Apple Silicon Mac. Device signing, provisioning and uploads are out of scope.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $(uname -s) != Darwin || $(uname -m) != arm64 ]]; then
  echo "Use an Apple Silicon Mac with Xcode and iOS and watchOS SDKs." >&2
  exit 2
fi
for tool in xcodegen xcodebuild swift rustup cargo python3 plutil; do
  command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 2; }
done
unset TEAM PROFILE IDENTITY DEVICE CARGO_TARGET_DIR
git rev-parse HEAD
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
xcrun --sdk watchos --show-sdk-version
xcodegen --version
swift --version
python3 -c 'import tomllib' || { echo "Use Python 3.11 or newer" >&2; exit 2; }
python3 tests/test_repository.py
python3 app/watchos/Tests/test_release.py
swift test --package-path app/apple-shared
swift test --package-path app/device-library
(
  cd app/gpui-ios
  rustc --version
  cargo test --locked
  cargo build --locked --target aarch64-apple-ios-sim
)
cargo fetch --locked --manifest-path app/input-editor/Cargo.toml
app/input-editor/check.sh
cargo test --locked --manifest-path app/desktop/Cargo.toml --features companion --bins
# The helper validates the embedded Watch app, identifiers, icons, privacy and dSYMs
# and returns before any signed export or App Store Connect operation.
app/gpui-ios/scripts/ios_testflight_release.sh --no-codesign --build-name 1.0.0 --build-number 19
git diff --exit-code -- '*.lock' '*.toml' '*.entitlements' '*.yml'
echo "Unsigned checks complete. Report the archive path above and any untracked files."
git status --short
