# Setup

How to build, sign, test and beta-upload the app. Read this first on a new
machine or when setting up CI again. Release steps are in [RELEASE.md](RELEASE.md).

## What you need

- A Mac with a current Xcode (the CI runner uses Xcode on macOS 26).
- An Apple Developer account, for signing and for beta uploads.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`.

## Build from source

```sh
git clone https://github.com/rudsvar/initiative.git
cd initiative
git config core.hooksPath .githooks   # enables the public-repo check on commit
xcodegen generate
open initiative.xcodeproj
```

`initiative.xcodeproj` is generated from `project.yml`. Edit `project.yml` and run
`xcodegen generate` again. Do not hand-edit the project.

Simulator builds work without a team. To run on a phone, set your team:

```sh
cp Config/Signing.local.xcconfig.example Config/Signing.local.xcconfig
```

Then put your 10-character team ID (from the developer membership page) in
`Config/Signing.local.xcconfig`. That file is git-ignored. Do not put the team ID
in `project.yml` or any other tracked file.

Run the tests from the command line:

```sh
xcrun simctl list devices available            # pick a UDID
xcodebuild test -scheme initiative -destination "platform=iOS Simulator,id=<UDID>"
```

## Identifiers

- Bundle ID: `xyz.rudsvar.initiative`. It is registered in the developer portal.
  Changing it creates a new app and loses on-device data, so keep it.
- Home-screen name: `INFOPLIST_KEY_CFBundleDisplayName` in `project.yml`. Changing
  it does not affect signing.
- Version: `MARKETING_VERSION` in `project.yml` (the version users see), set
  as in "Versioning" in `CLAUDE.md`. Build numbers are not in the repo: CI sets
  them from the run number on every upload.
- Export compliance: `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption` is `NO`, because
  the app only uses the system's HTTPS.

## Continuous integration

| Workflow | File | When it runs | What it does |
| --- | --- | --- | --- |
| Public repo check | `.github/workflows/public-check.yml` | Every branch push and pull request, and first in every beta upload | Runs `scripts/public-check.sh`, then generates the project from `project.yml` and runs the test suite. |
| Beta upload | `.github/workflows/testflight.yml` | A `beta-*` tag, or by hand (`workflow_dispatch`) | After the check and tests pass, archives the Release build and uploads it for beta testing. |

### Beta uploads

A push to `main` uploads nothing. To send a build to testers, tag a commit that
is on `main` with the date, and push that tag:

```sh
git tag beta-2026-11-29
git push origin beta-2026-11-29
```

Add `.2`, `.3` and so on for further betas the same day. Use a plain tag with no
message: the public-repo check does not read tag names or tag messages, and both
are public. The tag name is only a label; CI sets the build number.

The public check always runs again for a beta. The tests are skipped only if a
push of the same commit has already passed them. If that run failed, is still
going or never happened, the beta runs them itself. So tag after the run for
`main` has passed.

To upload without a tag, run `gh workflow run testflight.yml`, or use "Run
workflow" on the site. It follows the same rules for the check and tests.

`v*` tags mark store releases (see [RELEASE.md](RELEASE.md)) and upload nothing.

### Repository secrets

Set these under the repository's Settings → Secrets and variables → Actions.

| Secret | Used by | Value |
| --- | --- | --- |
| `BANNED_TERMS` | Public repo check | Contents of `scripts/banned-terms.local` (git-ignored, keep your own copy). Without it the check fails on purpose. |
| `ASC_KEY_ID` | Beta upload | Key ID of the Apple API key. |
| `ASC_ISSUER_ID` | Beta upload | Issuer ID of the same key. |
| `ASC_KEY_P8` | Beta upload | Full text of the `.p8` key file. |
| `APPLE_TEAM_ID` | Beta upload | Your 10-character team ID. |

If any of the last four is missing, the beta upload skips with a notice instead of
failing.

### Apple API key

Create it in the developer portal under Users and Access → Integrations (team keys for the API).

- Use the **Admin** role. An App Manager key failed cloud signing with "Cloud
  signing permission error" and "No profiles for the bundle ID".
- Make one key per app, and name it after the app, so a key can be revoked alone.
- The `.p8` file can be downloaded once only. Store it in a password manager before
  pasting it into `ASC_KEY_P8`.

### Public-repo check

`scripts/public-check.sh` fails on trademark names, personal details, home-folder
paths and secret-looking files, in the tree and in every commit. The list of
trademark names is in `scripts/banned-terms.local`, which is git-ignored, so the
list itself never reaches the repo. Each line is one extended regex. Write
generic wording in comments, file names and commit messages (for example "beta"
for the beta program and "store" for the Apple store).

Run it before each push: `scripts/public-check.sh`.

## Store screenshots

`scripts/screenshots.sh <simulator-udid>` takes them on a Mac, using a simulator
with a 6.9-inch screen. A UI test (`ScreenshotTests`, scheme `screenshots`) taps
through a debug build showing a fixed fight (`Debug/ScreenshotFight.swift`), and
the images go to `build/screenshots`. The normal tests do not run it. Look at
every image before using it. The fight is taken in Abyssal (the default) and
then in every other theme, so there is a range to choose from.

The same scheme holds the other tests that need a running app: `LayoutTests`
(such as that a long session name stays clear of the buttons) and
`NavigationTests` (back goes one screen back). CI does not run them. Run them
after a layout or navigation change, with the matching class name:

```sh
xcodegen generate
xcodebuild test -scheme screenshots -only-testing:initiativeScreenshots/LayoutTests \
    -destination "platform=iOS Simulator,id=<UDID>"
```

## Working notes

- Redeploy to a phone after each finished change, with `xcrun devicectl`. The
  commands are in [CLAUDE.md](../CLAUDE.md#development-commands).
- New `.swift` files are picked up by XcodeGen automatically after
  `xcodegen generate`.
- Assets: the app icon lives in `initiative/Assets.xcassets/AppIcon.appiconset`
  (see the first item in [RELEASE.md](RELEASE.md)).
- XcodeGen only builds the icon when the asset catalog is listed under the
  target's `sources:`, not `resources:`, and the target sets
  `ASSETCATALOG_COMPILER_APPICON_NAME`. Both are set in `project.yml`.
- With `GENERATE_INFOPLIST_FILE: YES`, Info.plist values come only from
  `INFOPLIST_KEY_*` settings. A nested `infoPlist:` block is ignored. Check a built
  app with `plutil -p <App>.app/Info.plist`.
- The beta upload uses `automatic` signing with the API key, so the runner can
  create the profiles itself.
