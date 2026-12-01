# Release checklist

The app is in beta: CI uploads a build for each `beta-*` tag (see
[SETUP.md](SETUP.md#beta-uploads)). This file holds what is still open before a
public release in the Apple store, and the steps for doing it. Setup and CI are in [SETUP.md](SETUP.md).

Status (2026-11-29): in beta. The first public release is being prepared.

## Blocking items

- [ ] **App icon check.** Version 1.0 ships with the current icon (a die with speed
  lines). Check it at small sizes, in light and dark modes, and on the home
  screen. A hand-made logo can replace it in a later version and does not block
  the release.
- [x] **Privacy manifest.** `initiative/PrivacyInfo.xcprivacy` declares the use of
  `UserDefaults`. Recheck it when the app starts using another API that the store
  asks apps to declare.
- [ ] **Phone only.** Set in `project.yml` (decided 2026-11-29). Check the app on a
  tablet, where it runs as a phone app. No tablet screenshots are needed.
- [ ] **Name check.** The name is `Instant Initiative` (decided 2026-11-29). Check
  that the store record carries it, and that the home-screen label reads well
  after a fresh install.
- [ ] **Store listing text**, written in the owner's voice and checked against the
  rules in `CLAUDE.md` (no trademark names):
  - Name (up to 30 characters) and subtitle (up to 30 characters).
  - Description and "What's New" for version 1.0.1. The version in the store
    console must say 1.0.1 too.
  - Keywords (up to 100 characters, comma-separated, no spaces after commas).
  - Category (suggested: Utilities or Reference; check the store guidelines).
  - Copyright line.
- [x] **Privacy policy URL.** Required by the store. The app collects nothing, so
  the policy says so: no accounts, analytics, advertising or tracking, and all
  data stays on the device. It is `docs/PRIVACY.md`, at
  `https://github.com/rudsvar/initiative/blob/main/docs/PRIVACY.md`. Change it
  there first if the app's data use ever changes.
- [x] **Support URL.** The repo's Issues page,
  `https://github.com/rudsvar/initiative/issues`, so no email address is published.
- [ ] **Privacy questionnaire.** Answer "Data Not Collected" if that stays true.
  Recheck it after every feature change that adds network use or storage.
- [ ] **Age rating questionnaire.** Answer for a fictional combat tracker with no
  real-world violence depicted. Expect the lowest rating.
- [ ] **Screenshots.** The store requires at least one set for the medium
  phone display (6.3-inch, 1206 × 2622 pixels); other sizes are optional and scale from
  it (checked 2026-12-01). `scripts/screenshots.sh` takes them on a simulator, with
  the sample fight loaded (see `docs/SETUP.md`). Show the combat screen, the
  creatures list and one detail screen. Do not show anything personal in the
  sample data.
- [x] **Header and search results images.** Left empty on purpose for 1.0.1 (the
  store treats them as optional, and Apple reviews them too). Reconsider with the
  hand-made logo, in a later version.
- [x] **Mac availability.** Not offered on Apple silicon Macs for 1.0.1, on purpose:
  the app is built for touch (swipes, tapping a heart, a number pad) and has not
  been tried on a Mac. Try it there (the phone app running on the Mac) and
  consider turning it on in a later version.
- [ ] **Credits.** `README.md` and `NOTICE` carry the SRD 5.2.1 attribution. Check
  that the store description does not claim the content is original where it is
  not.
- [ ] **Export compliance.** Already set (`ITSAppUsesNonExemptEncryption` is `NO`).
  Confirm the store shows no question during upload.
- [ ] **Review notes.** Short note for the reviewer: what the app does, that no
  account or network is needed, and how to start a combat.
- [ ] **Pricing and availability.** Free. Choose the countries.

## Before submitting a build

- [ ] Work through the device check in [CLAUDE.md](../CLAUDE.md) on a real phone,
  including the Creatures stat columns, a saved session after relaunch, and the
  home-screen name after a fresh install.
- [ ] Run the full test suite and `scripts/public-check.sh`.
- [ ] Set `MARKETING_VERSION` in `project.yml` for the release (`1.0.1` for the
  first; after that, as in "Versioning" in `CLAUDE.md`). Build numbers come from
  CI.
- [ ] Update `CHANGELOG.md`: move "Unreleased" under the version number, using the
  date of release.
- [ ] Tag the release commit for beta, wait for the upload to finish, and check it
  processed without warnings. Then pick that build for the version in the store
  console.
- [ ] Ask the owner to try the release build from the beta program first, and to
  confirm it.

## Submitting

1. In the store console, create the app record with bundle ID
   `xyz.rudsvar.initiative` (only if it does not exist yet).
2. Create a new version, enter the listing text and screenshots from above.
3. Select the processed build. Fill in the review notes, the privacy and age
   answers, and the support and privacy URLs.
4. Submit for review. Review can take a day or more. A rejection is returned with
   a reason; fix it, upload a new build with a new beta tag, and resubmit.
5. After approval, choose the release date (manual or automatic), then release.

## After release

- Tag the release commit (`git tag v<version> <sha>`, then push the tag).
- Keep tagging betas for the next version, but set the next
  `MARKETING_VERSION` only when that version starts.
- Review this file and fix any step that did not match what happened.
