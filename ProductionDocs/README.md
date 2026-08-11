# Retired LaundryTime Prototype Documentation

**Archived:** 2026-08-10

The files formerly stored in this directory described the October 2025 LaundryTime
prototype. They were removed from the working tree because they were incompatible with the
current Laundry Pets implementation and repeatedly presented design intentions as completed,
production-ready behavior.

Among other conflicts, the retired documents specified iOS 15, MVVM view models with
per-pet timer services, UserDefaults timer persistence, mutable health decay (including a
death path), and model shapes that no longer exist. The current app targets iOS 18 and uses
the domain engine, SwiftData store, absolute-deadline state machine, derived recoverable care
state, and notification reconciliation described in [ARCHITECTURE.md](../ARCHITECTURE.md).

Git history remains the archive if the old prototype reasoning is ever needed. It must not be
used as implementation guidance or release evidence.

Current documentation:

- [Product](../PRODUCT.md)
- [Architecture](../ARCHITECTURE.md)
- [Workspace setup](../WORKSPACE_SETUP.md)
- [Testing](../TESTING.md)
- [Release checklist](../RELEASE_CHECKLIST.md)
