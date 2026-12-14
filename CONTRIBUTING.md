# Contributing

Start with a small, reproducible issue. For layout or shortcut changes, add a test to `SparrowTests` and run `./scripts/test.sh`. If a change needs live Accessibility access or more than one display, describe that manual check separately. Use synthetic display layouts and window titles in tests and screenshots.

Changes affecting how windows move should explain the coordinate assumptions, whether a window starts on another display, and what happens at screen boundaries.
