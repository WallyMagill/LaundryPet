# Laundry Pets Architecture

## Objective

Laundry Pets uses a small domain engine with injected adapters. Durable laundry facts are the single source of truth; views, countdown redraws, and notifications are projections of those facts.

```text
SwiftUI features
    ↓ user intents / immutable screen snapshots
@MainActor AppModel + Router
    ↓
LaundryEngine actor
    ├── pure CycleStateMachine
    ├── pure CareStatePolicy and RecurrenceCalculator
    ├── LaundryStore
    │       └── SwiftDataLaundryStore @ModelActor
    ├── NotificationReconciler
    │       └── NotificationClient
    └── ClockClient + CalendarClient
```

## Boundaries

- SwiftUI does not fetch or mutate SwiftData directly.
- SwiftData `@Model` instances stay inside the persistence boundary. Other layers exchange immutable `Sendable` values.
- The state machine receives state, an intent, and a supplied time; it never reads `Date.now`, sleeps, schedules a timer, or posts a notification.
- The engine commits a transition before reconciling external effects.
- Notifications are derived from current persisted facts. They are never a second timer database.
- Countdown rendering derives remaining time from an absolute deadline. Display ticks never persist data.
- Settings have one versioned store. Notification, sound, and haptic adapters do not keep independent preference state.

## Domain model

### Pet

A pet owns a name, laundry category, recurrence rule, character identifier, default routine, next due date, and optional active-cycle identifier. Mood/health is not persisted; gentle care state is derived from these facts and the supplied current time.

### Routine

A routine is an ordered list of value-type steps. Presets and custom routines use the same representation. Supported kinds are wash, dry, hang dry, put away, and custom. A step is timed or manual.

### Cycle

A cycle snapshots its entire routine when it starts. Later routine edits affect only future cycles. Its current step has one of three phases:

- `ready`: the physical step has not started.
- `timing`: the step has an immutable start date and absolute deadline.
- `awaitingAction`: time elapsed and explicit physical confirmation is required.

A completed timer never starts the next physical stage. User intent does.

### Events and history

Each committed transition appends a sequenced event. The current cycle aggregate remains authoritative; events provide truthful history and diagnostics without requiring event sourcing.

## Persistence

The clean-slate schema begins as `LaundrySchemaV1` with an explicit migration plan. SwiftData records store stable UUID references and encoded value snapshots instead of leaking live relationships across actor boundaries.

Every mutating store operation explicitly saves or rolls back. Starting a cycle validates and writes the pet's active-cycle pointer in the same isolated operation. Final completion atomically completes the cycle, clears that pointer, updates recurrence facts, and records the event.

## Reconciliation

Lifecycle reconciliation runs after bootstrap, when the scene becomes active, after every transition, after notification/settings changes, before routing notification responses, and after significant time changes.

1. Load pets and active cycles.
2. Repair or surface invalid references; never reinterpret a storage failure as an empty list.
3. Apply `timerElapsed` to each expired timing phase.
4. Derive the desired notification set from the committed snapshot and current preferences.
5. Diff desired notifications against pending app-owned requests.
6. Cancel stale requests and schedule missing or changed requests.
7. Publish a new immutable UI snapshot and arm the earliest foreground wake.

Repeated reconciliation against unchanged facts must make no transition, append no event, and schedule no duplicate notification.

## Notification identity and routing

App-owned identifiers are deterministic:

- `lp.cycle.<cycle-id>.step.<index>.deadline`
- `lp.pet.<pet-id>.due`

Payloads carry a schema version, pet ID, optional cycle ID, step index, and expected cycle revision. A stale payload may navigate to the relevant pet, but it may not mutate a newer cycle. The notification-center delegate is installed before launch completes and funnels responses through reconciliation before routing.

## Required invariants

1. A pet has zero or one active cycle; different pets may each have one.
2. An active cycle owns a valid immutable routine snapshot and in-range step index.
3. Only a timing phase has a deadline.
4. Timer expiration and lifecycle reconciliation are monotonic and idempotent.
5. Time passing never claims a physical laundry action occurred.
6. Routine edits do not alter active cycles.
7. Cancellation never increments completion history or streaks.
8. Care state is derived, recoverable, and has no death path.
9. Stale notification actions cannot mutate current state.
10. Persistence failures surface a recovery state instead of false emptiness.
11. Views contain no workflow transitions, persistence queries, or timer side effects.

## Future extensions

The pure domain values and snapshot interfaces can move to a local package when a widget, Live Activity, or iCloud-backed store is actually introduced. The first release adds no APNs, BGTaskScheduler, CloudKit, App Group, or widget entitlement.
