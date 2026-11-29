# Initiative

A free, ad-free initiative tracker for tabletop RPG combat, for iOS.

## What it does

- Tracks turn order, hit points, conditions, and effects for a combat.
- Keeps saved creatures and encounters, and saves the current fight automatically.
- Runs offline. It is designed to collect nothing: no accounts, analytics or ads.

## Credits

Some built-in creatures use stat blocks from the System Reference Document 5.2.1,
licensed under CC BY 4.0. See [NOTICE](NOTICE).

## Status

In beta, and being prepared for its first public release in the store
(2026-11-29). The final name is not decided. Building it needs an Apple Developer account.

## AI use

[![AI:X EXECUTE](https://img.shields.io/badge/AI-EXECUTE-grey?style=flat&logoSize=auto&labelColor=13171f)](https://0rwx.com)

Most of the code was written with an AI coding assistant. The project is
labelled **AI:X** in the [0rwx framework](https://0rwx.com/).

## Build

Requires Xcode and iOS 17 or later.

```sh
xcodegen generate
open initiative.xcodeproj
```

The `.xcodeproj` is generated from `project.yml`; edit that file, not the project.

Signing, CI secrets and the beta upload are described in [docs/SETUP.md](docs/SETUP.md).
The open items before a public release are in [docs/RELEASE.md](docs/RELEASE.md).

## Licence

MIT. See [LICENSE](LICENSE).
