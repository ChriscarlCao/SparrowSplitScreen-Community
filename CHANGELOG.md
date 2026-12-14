# Changelog

## 0.1.1

- Isolate Community layouts and settings in their own Application Support folder. Community starts fresh on first launch and does not migrate or modify the legacy Sparrow folder.
- Verify that Community saves and reloads both files while leaving a seeded legacy store unchanged.
- Remove a machine-specific path from third-party notices without changing attribution.

## 0.1.0

- Native menu-bar app with editable, named window zones and shortcuts.
- Separate layouts for multiple displays and local settings.
- Includes isolated logic tests and build instructions; live multi-display reconnection is not yet part of automated testing.
