# SparrowSplitScreen

A native macOS menu-bar window manager for people who want labeled, fixed zones instead of a single grid for every display.

- Draw and edit zones of different sizes on each display.
- Assign shortcuts to place the focused window into a zone.
- Keep layouts locally. Reconnecting a display can restore its saved layout when macOS reports the same display identity.

SparrowSplitScreen does not need an account or a model API. The app needs macOS Accessibility permission to move and resize other apps' windows. You can revoke that permission in System Settings → Privacy & Security → Accessibility. The optional launch-at-login setting can be turned off in the app.

## Run from source

Requires macOS 26 or later. The public candidate is build-tested on Xcode 27.3; earlier toolchains have not been verified. Install [XcodeGen](https://github.com/yonaskolb/XcodeGen) using its documented instructions.

    xcodegen generate
    open Sparrow.xcodeproj

Select the **Sparrow** scheme and build and run from Xcode. If signing settings are required, select a local development signing identity. If you want only a build and logic-test result, run:

    ./scripts/test.sh

These tests don't grant Accessibility permissions or exercise an actual multi-monitor disconnect. To test the visible behavior, use an empty test window: create a left-side zone, grant Accessibility, move the test window with its shortcut, and verify each display retains its layout after quitting and reopening the app.

## Report a bug

Please include the macOS version, display count and arrangement, steps to reproduce, and what happened. Do not attach personal windows, display serial numbers, or other sensitive information.

See [third-party notices](THIRD_PARTY_NOTICES.md). The project is released under the [MIT License](LICENSE). The v0.1.0 release is source-only; no signed or notarized installer is provided.
