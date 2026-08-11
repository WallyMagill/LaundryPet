# Laundry Pets Workspace Setup

**Last verified against the repository:** 2026-08-10

Xcode is the supported build, test, simulator, and signing environment for Laundry Pets.
VS Code or Cursor can be used for editing, but their checked-in tasks are conveniences rather
than the source of truth for destinations or release settings.

## Requirements

- macOS capable of running an Xcode release with the iOS 18 SDK and Swift 6
- Xcode and its command-line tools
- at least one installed iOS 18 or later iPhone simulator for tests
- a physical iPhone, Apple development identity, and provisioning only for the real-device
  and signed-release gates

The project has no package-manager dependencies, backend, account, or secret environment
variables. SwiftLint and SwiftFormat are optional local tools; install them only if you plan
to run their repository configurations.

## First-time setup

Verify the selected developer directory:

```sh
xcode-select --print-path
xcodebuild -version
```

If the selected path is not the intended Xcode installation, change it through Xcode's
Locations settings or with `xcode-select` using an administrator account.

Open `LaundryPets.xcodeproj`, select the shared `LaundryPets` scheme, and choose an installed
iPhone simulator. The shared scheme uses `LaundryPets.xctestplan`, which includes both
`LaundryPetsTests` and `LaundryPetsUITests`.

## Command-line checks

Inspect the project without choosing a simulator:

```sh
xcodebuild -project LaundryPets.xcodeproj -scheme LaundryPets -list
xcodebuild -project LaundryPets.xcodeproj -scheme LaundryPets -showTestPlans
```

Build Debug or Release for the generic simulator destination without signing:

```sh
xcodebuild -project LaundryPets.xcodeproj \
  -scheme LaundryPets \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build

xcodebuild -project LaundryPets.xcodeproj \
  -scheme LaundryPets \
  -configuration Release \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

List installed test destinations before copying a simulator name into a command:

```sh
xcrun simctl list devices available
```

See [TESTING.md](TESTING.md) for test commands and result-bundle guidance.

## Optional editor tooling

The repository contains `.vscode` settings, tasks, snippets, and extension recommendations,
plus `.swiftlint.yml` and `.swiftformat`. Treat the named simulator in an editor task as a
local default: choose an installed device if that name is unavailable. Running a formatter
changes source files, so review its scope before using it in a dirty worktree.

The retired `ProductionDocs` suite and legacy `.cursor/rules` content described the earlier
LaundryTime prototype and are not implementation authority. For code decisions, use
[PRODUCT.md](PRODUCT.md), [ARCHITECTURE.md](ARCHITECTURE.md), current source, and tests.

## Local data and test isolation

Normal launches use the app's persistent SwiftData store and standard UserDefaults settings.
UI-test launches pass `-ui-testing`, which selects an in-memory SwiftData store, an isolated
settings suite, a process-local notification client, and disabled haptics. Debug-only seeded
scenarios also use ephemeral storage. These launch modes must not be used as evidence of
normal persistence, device notification delivery, or signing behavior.

## Before release work

A successful local build is only one release gate. Freeze the candidate identity and follow
[RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) before archiving, uploading, distributing through
TestFlight, or submitting to App Review. Those externally visible actions require explicit
release-owner approval.
