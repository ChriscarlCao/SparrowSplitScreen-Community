# Third-party notices

Sparrow is original Swift/SwiftUI code. It studies and adapts ideas from the
two MIT-licensed projects below; no source files are vendored. Both licences
are reproduced in full as required.

---

## Rectangle

https://github.com/rxhanson/Rectangle

Sparrow's Accessibility-based window movement — capturing the focused
window, reading and writing `kAXPositionAttribute` / `kAXSizeAttribute`,
screen detection, gap insets and the interpolated move animation with a
final verification — follows Rectangle's approach. Rectangle itself is based
on Spectacle.

```
MIT License

Copyright (c) 2019-2026 Ryan Hanson
Based on the Spectacle app, Copyright (c) 2017 Eric Czarny eczarny@gmail.com

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## Droppy Code

https://github.com/kalki-kgp/droppy-code

Sparrow's design language — tinted Liquid Glass surfaces, capsule controls,
rounded window chrome, tile hues, the 26-palette theme structure and the
grouped settings layout — is derived from Droppy Code's SwiftUI design
system.

```
MIT License

Copyright (c) 2026 T3 Tools Inc.
Copyright (c) 2026 Jordy Spruit

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## Local component reserve

`/Volumes/CHRISCARL/Migration/Users/chriscarl/开发工具和组件`

The reserve was used as a read-only selection catalogue, following its own
routing rules and licence checks:

- **liquid-glass** (MIT) — concept notes on refraction and lensing. Sparrow
  uses the native macOS 26 `glassEffect` API, not the reserve's WebGL code.
- **transitions-ui-reserve** — 36 in-app motion recipes. Only timing and
  reduce-motion behaviour informed Sparrow's small animations.
- **bluma-ui-reserve** — metadata-only entries (no SwiftUI source was
  present). The "Scrub Field" interaction model inspired `ScrubField`, which
  is implemented from scratch with SwiftUI gestures and a text-entry mode.
- **ui-reserve-router** — read-only selection rules; no code.

No files from the reserve are copied into this repository. Droppy Code also
exists there as a private reference source; its licence above governs the
design ideas used here.

---

## Apple

SF Symbols are used through `NSImage(systemSymbolName:)` and SwiftUI's
`Image(systemName:)` under Apple's SF Symbols licence. Liquid Glass APIs are
part of the macOS SDK. No Apple sample code is redistributed.