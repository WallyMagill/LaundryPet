# Laundry Pets

Laundry Pets is an iPhone-first laundry companion built with SwiftUI. A pet represents a
recurring laundry responsibility—such as towels, sheets, everyday clothes, or a family
member—and guides that responsibility through a reusable wash routine.

The current app targets iOS 18 and is local-only: no account, network connection,
advertising, subscription, analytics, or cloud service is required.

## Current implementation

The source currently includes:

- first-run onboarding and one-pet use that stands on its own;
- creation, editing, and deletion of multiple laundry companions;
- preset and custom routines with timed and manual steps;
- one active cycle per pet, with different pets able to run cycles simultaneously;
- absolute-deadline timers that reconcile after foregrounding, relaunch, and significant
  time changes;
- optional local reminders with payload and revision checks;
- local SwiftData persistence for pets, routines, cycles, and history;
- local settings for reminders, sounds, haptics, and appearance; and
- unit, persistence, notification, and UI test targets.

This inventory describes code in the repository. It is not a claim that the app has passed
every release gate or real-device acceptance test.

## Start here

- [PRODUCT.md](PRODUCT.md) — product intent, constraints, and experience principles
- [DESIGN.md](DESIGN.md) — canonical visual system, care-state presentation, motion, and
  accessibility contract
- [ARCHITECTURE.md](ARCHITECTURE.md) — current domain, persistence, timer, and notification
  boundaries
- [WORKSPACE_SETUP.md](WORKSPACE_SETUP.md) — supported toolchain and local setup
- [TESTING.md](TESTING.md) — test plan, commands, and evidence expectations
- [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) — release gates and required evidence
- [APP_STORE_METADATA.md](APP_STORE_METADATA.md) — candidate listing copy, not proof of
  submission readiness
- [ProductionDocs/README.md](ProductionDocs/README.md) — archive note for the retired
  LaundryTime prototype documents

## Architecture at a glance

```text
SwiftUI features
    ↓ intents and immutable snapshots
@MainActor AppModel
    ↓
LaundryEngine actor
    ├── pure cycle, recurrence, and care policies
    ├── SwiftDataLaundryStore @ModelActor
    ├── NotificationReconciler → UserNotifications
    └── injected clock and calendar clients
```

Durable laundry facts are the source of truth. SwiftUI views do not query SwiftData or own
workflow transitions. Timers persist absolute dates rather than decrementing counters, and
notifications are derived reminders rather than a second timer database. See
[ARCHITECTURE.md](ARCHITECTURE.md) for the invariants.

## Quick start

1. Install a current Xcode release that supports iOS 18 and Swift 6.
2. Open `LaundryPets.xcodeproj`.
3. Select the shared `LaundryPets` scheme and an installed iPhone simulator.
4. Build and run with **Command-R**, or run the shared `LaundryPets` test plan with
   **Command-U**.

There are no package-manager dependencies or service credentials required for local builds.
For repeatable command-line builds and tests, use the commands in
[WORKSPACE_SETUP.md](WORKSPACE_SETUP.md) and [TESTING.md](TESTING.md).

## Release status

The repository contains release-oriented metadata, privacy declarations, icons, character
art, and automated tests. Those artifacts do not by themselves prove a production-ready
archive, physical-device timer and notification behavior, accessibility acceptance,
TestFlight acceptance, or App Store approval. Record those outcomes independently in
[RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) for the exact candidate commit and archive.
