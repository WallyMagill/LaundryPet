# Laundry Pets Testing

**Last verified against the repository:** 2026-08-11

The shared `LaundryPets` scheme uses `LaundryPets.xctestplan`. The plan enables app code
coverage, runs in English (United States), and contains:

- `LaundryPetsTests` — Swift Testing suites for the domain state machine, routines and
  recurrence, SwiftData store invariants, notification planning/reconciliation, payloads,
  and settings persistence;
- `LaundryPetsUITests` — XCTest journeys for onboarding, one- and multi-pet management,
  manual and timed cycle behavior, completion/history, privacy, and settings surfaces.

Test source being present is not evidence that it passes on the current commit.

## Current local verification

The current release-branch checkpoint is based on commit
`1cc6d3e3ada8e49c32efac7ff55b0d4249be7fc4`, but it is not the frozen final
candidate. Owner URLs and metadata, signing, and device/TestFlight inputs remain
unresolved. The evidence below applies to the ReleaseCheckpoint Final working tree
as tested on 2026-08-11 with Xcode 26.6 (17F113):

- authoritative full plan: **96 passed, 0 failed, 0 skipped** — 86 unit tests and
  10 serial UI journeys on the arm64 iPhone 16 Plus simulator, iOS 18.6,
  English (United States), Debug, with CLI parallel testing disabled;
- result bundle: `/private/tmp/LaundryPets-ReleaseCheckpoint-Final-20260811.xcresult`;
- app line coverage: **81.76%** — 10,566 of 12,923 executable lines in
  `LaundryPets.app`;
- device-extremes matrix: full **9 of 9 UI journeys passed on each device**
  during the final remediation on arm64 iPhone SE (3rd generation) and iPhone
  16 Pro Max simulators / iOS 18.6 (22G86), English (United States), in
  `/private/tmp/LaundryPets-DeviceExtreme-SE3-PostAX2-20260811.xcresult` and
  `/private/tmp/LaundryPets-DeviceExtreme-16ProMax-PostAX2-20260811.xcresult`;
  after the final reachability helper adjustment, the current-source AX5
  long-content journey passed 1 of 1 on both devices in
  `/private/tmp/LaundryPets-DeviceExtreme-SE3-Final-PostAX3-20260811.xcresult`
  and
  `/private/tmp/LaundryPets-DeviceExtreme-16ProMax-Final-PostAX3-20260811.xcresult`;
- independent visual inspection passed default Light, default Dark,
  Accessibility XXXL timing, and standard/Accessibility long-content layouts
  on both extreme simulators with no clipping, overlap, unreachable control, or
  simulator-layout blocker;
- conditional external-link seam: 14/14 focused unit tests passed in
  `/private/tmp/LaundryPets-ExternalLinks-Hardened2-Unit-20260811.xcresult`, 2/2
  focused UI tests passed in
  `/private/tmp/LaundryPets-ExternalLinks-Hardened2-UI-20260811.xcresult`, and
  the conditional link rows passed 1/1 on iPhone SE (3rd generation) at Large
  in `/private/tmp/LaundryPets-SE3-ExternalLinks-Large-20260811.xcresult` and
  1/1 at Accessibility XXXL in
  `/private/tmp/LaundryPets-SE3-ExternalLinks-AXXXL-20260811.xcresult`. Unit
  coverage verifies exact URL parsing and configuration mapping; UI coverage
  scrolls to the rows and verifies conditional presence or absence, labels,
  accessibility semantics, and reachability without activating either link or
  launching a browser;
- independent security and accessibility re-audit of the conditional link seam:
  PASS;
- English catalog: 355 compiler-extracted entries, 0 missing and 0 stale;
- strict SwiftLint: 0 violations across 69 Swift files;
- ReleaseCheckpoint Final Xcode static analysis: exit 0 with DerivedData at
  `/private/tmp/LaundryPets-ReleaseCheckpoint-Final-Analyze-20260811-DerivedData`;
  and
- ReleaseCheckpoint Final unsigned Release archive: passed at
  `/private/tmp/LaundryPets-ReleaseCheckpoint-Final-Unsigned-20260811.xcarchive`.

The unsigned archive contains the arm64 iPhone app with bundle
`dev.waltermagill.LaundryPets`, version 1.0 build 1, iOS 18.0 minimum,
portrait-only/full-screen metadata, compiled assets and app icons,
`ITSAppUsesNonExemptEncryption=false`, and a privacy manifest byte-identical to
source. It links only Apple system frameworks/libraries, now including
Network.framework for strict configured-host validation. The executable and
dSYM UUID match at `079B725C-8E8F-3C6D-B079-FD92AB104B6B`, and no production
source was newer than the archive when inspected. Generated Info.plist keys
`LaundryPetsPrivacyPolicyURL` and `LaundryPetsSupportURL` are present but empty,
so the conditional links are absent.

Debug-only automation and failure-injection seams are compiled out of Release.
The Release configuration does not define `DEBUG`; launch-argument parsing,
ephemeral and seeded stores, deterministic notification/settings doubles,
`AppModel` seed scenarios, and the SwiftData transaction failpoint are guarded
by `#if DEBUG`. A symbol/string scan of the archived executable found none of
the seam type or method names, UI-test launch flags, seed arguments, or
`.invalid` fixture hosts, and the app bundle contains no test bundle. The empty
signing identity/team and absent code signature are expected: this proves local
archive structure and Debug-seam stripping, not signing, Organizer validation,
export, upload, or distribution.

The current plan also covers delivered-notification privacy cleanup. Deleting
one companion removes only app-owned delivered notifications whose decoded
payload identifies that companion, while preserving another companion's and
foreign notifications. Delete All removes every app-owned delivered
notification, including malformed app-owned payloads, while preserving foreign
notifications. Both paths run only after the durable deletion succeeds; normal
reconciliation separately clears stale pending requests. The Release archive
audit confirms that the live delivered-notification cleanup protocol and client
selectors are present while the Debug/test seams remain absent.

Earlier timer stress passed five of five repeated add-time, end-cycle, and
history journeys in
`/private/tmp/LaundryPets-TimerPostFix-20260811-0040.xcresult`. That remains
useful targeted development evidence, but it predates the later adaptive-layout
change; the current full plan above is the authoritative post-fix regression.

The authoritative full-plan command was:

```sh
xcodebuild -quiet \
  -project LaundryPets.xcodeproj \
  -scheme LaundryPets \
  -testPlan LaundryPets \
  -configuration Debug \
  -destination 'platform=iOS Simulator,id=61DA36B3-3E95-44C4-9D6A-1179CFFA4FFC' \
  -parallel-testing-enabled NO \
  -derivedDataPath /private/tmp/LaundryPets-ReleaseCheckpoint-Final-20260811-DerivedData \
  -resultBundlePath /private/tmp/LaundryPets-ReleaseCheckpoint-Final-20260811.xcresult \
  test
```

The authoritative unsigned-archive command was:

```sh
xcodebuild -quiet \
  -project LaundryPets.xcodeproj \
  -scheme LaundryPets \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath /private/tmp/LaundryPets-ReleaseCheckpoint-Final-Unsigned-20260811.xcarchive \
  -derivedDataPath /private/tmp/LaundryPets-ReleaseCheckpoint-Final-Archive-20260811-DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  archive
```

All earlier full-plan bundles, analysis outputs, and unsigned archives are
superseded by the ReleaseCheckpoint Final evidence above. Do not use an earlier
artifact to approve the current working tree.

Re-run these gates after freezing a candidate commit. A dirty working-tree result is useful
development evidence, but it is not distributable-candidate evidence.

## Run from Xcode

1. Open `LaundryPets.xcodeproj`.
2. Select the `LaundryPets` scheme and an installed iPhone simulator.
3. Confirm the `LaundryPets` test plan is active.
4. Run all tests with **Command-U**, or select an individual test from the Test navigator.

## Run from the command line

First list available simulators:

```sh
xcrun simctl list devices available
```

Then substitute an installed device and OS in the destination below. Use a new result-bundle
path for every run; `xcodebuild` will not overwrite an existing bundle.

```sh
xcodebuild -project LaundryPets.xcodeproj \
  -scheme LaundryPets \
  -testPlan LaundryPets \
  -destination 'platform=iOS Simulator,name=<installed iPhone>,OS=<installed version>' \
  -resultBundlePath '<unique-path>.xcresult' \
  test
```

Focused runs can append one of these selectors before `test`:

```text
-only-testing:LaundryPetsTests
-only-testing:LaundryPetsUITests
```

UI tests are non-parallel in the shared plan. Their launch arguments select ephemeral storage
and a process-local notification implementation, avoiding contamination from the developer's
normal app data and notification center.

## What automated tests do not prove

Simulator and in-memory test results do not replace evidence for:

- background, terminated, locked-device, and clock-change behavior on a physical iPhone;
- delivery timing, sounds, actions, and routing of real local notifications;
- publication, TLS/content correctness, and availability of the eventual
  privacy/support pages, App Store metadata parity, or opening those live URLs
  through Safari on a physical device; the deterministic seam tests do not
  launch Safari;
- signed installation, signed-archive contents, provisioning, upload, or
  TestFlight processing;
- physical-device VoiceOver, Dynamic Type, Reduce Motion, contrast, and
  touch-target acceptance (the simulator/source matrix is recorded separately
  in the release checklist); or
- battery, memory, launch, animation, and scrolling quality on representative hardware.

Use [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) to record those gates separately.

## Evidence to retain

For a candidate run, preserve the commit SHA, Xcode version, simulator/device and OS, exact
command, complete exit code/log, `.xcresult` path, executed-test count, failures, and coverage
report. A truncated log or a previous candidate's result is not a current PASS.
