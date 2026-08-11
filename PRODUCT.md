# Laundry Pets

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

Laundry Pets is for people who intend to keep up with recurring laundry but lose momentum between noticing a load, starting it, moving it, and putting it away. It is designed for ordinary household use, especially for someone who wants a warmer form of motivation than a chore list or alarm.

A pet represents a recurring category of laundry or a person whose laundry the user manages, such as towels, sheets, everyday clothes, or a family member. One pet is a complete, intentional experience; multiple pets are supported without becoming the product's focus.

## Product Purpose

Laundry Pets helps people complete laundry by turning each recurring laundry responsibility into a companion they care for. The practical job is to make the next step unmistakable, preserve timers reliably across app lifecycle changes, and bring the user back at the right moment. The emotional job is to make finishing laundry feel caring, satisfying, and worth returning to.

Success means users move loads through their chosen routine, put them away, and build a sustainable habit without feeling judged by the app.

## Positioning

Laundry Pets is a “Tamagotchi for clothes”: the pet is not a generic reward layered on a task list. Each companion embodies a real recurring laundry responsibility, and its gentle care state, active routine, history, and celebrations make that responsibility feel alive.

## Operating Context

Users create a pet for a laundry category or person, choose a routine, and return when that laundry is due. Starting care begins a staged laundry cycle. Timed stages continue against absolute deadlines while the app is backgrounded or terminated. Local notifications identify the pet and next action, and opening or acting on a notification restores the correct cycle state.

Supported routine presets include:

- Wash → Dry → Put Away
- Wash → Hang Dry → Put Away
- Wash → Dry
- A sensible user-defined sequence

Each pet can have at most one active cycle. Different pets can have active cycles simultaneously. Completing the final stage restores the pet's care state, records useful history, and celebrates progress.

## Capabilities and Constraints

- Native, iPhone-first SwiftUI application targeting iOS 18 and later.
- Fully local first release with no account, advertising, subscription, analytics, or required network connection.
- One-pet use must never feel like an empty or limited version of the product.
- Multiple pets, configurable recurring routines, simultaneous per-pet cycles, stage timers, history, streaks, and progress feedback are first-release capabilities.
- Timer, persistence, notification, and lifecycle behavior must be deterministic, testable, and independent of view lifetime.
- Notifications are local, permission-aware, actionable, and routed to the relevant pet and cycle.
- Architecture may anticipate iCloud sync, widgets, Live Activities, and other Apple-platform extensions, but the first release does not prematurely implement them.
- The persistence model is a clean slate; compatibility with the prototype's local data is not required.
- External submission remains a separate approval gate after release-readiness evidence is presented.

## Brand Commitments

The product name is **Laundry Pets**.

The experience is charming, emotionally engaging, calm, and useful for adults. It is playful without feeling childish. Pet states are gentle, expressive, recoverable, and encouraging. Death, punishment, shame, harsh neglect language, and manipulative pressure are prohibited.

The character and supporting illustration system will be original, coherent, production quality, and suitable for a native iOS app. Generated assets must follow a single documented character bible rather than an inconsistent collection of one-off images.

## Evidence on Hand

The repository contains a runnable SwiftUI/SwiftData prototype and product notes that demonstrate the original concept, timer ambitions, and rough flow. They are reference material rather than product authority.

The existing in-app visuals are mostly SF Symbols and generic SwiftUI styling. The three existing app-icon variants are the same prototype image, and there is no approved production character system, user research, testimonials, commercial proof, or analytics data. Future work must not fabricate those forms of evidence.

## Product Principles

1. **The next step is always clear.** At any moment, the user can tell which pet needs attention, what action comes next, and when it is due.
2. **Reliability creates trust.** Timers and notifications reconcile from durable facts, survive lifecycle changes, and never depend on a screen remaining alive.
3. **Care motivates; guilt does not.** The product rewards return and recovery without punishment, death, or shame.
4. **One companion is enough.** The core experience is emotionally and functionally complete for a user with a single recurring laundry responsibility.
5. **Delight serves completion.** Character, motion, sound, and celebration make the laundry workflow memorable without obscuring controls or accessibility.

## Accessibility & Inclusion

The release must support Dynamic Type, VoiceOver, sufficient contrast, Reduce Motion, non-color state communication, generous touch targets, and layouts that remain usable across supported iPhone sizes. Copy must be plain, encouraging, and understandable without relying on pet metaphors alone. Localization readiness is required even though the initial release language is English.
