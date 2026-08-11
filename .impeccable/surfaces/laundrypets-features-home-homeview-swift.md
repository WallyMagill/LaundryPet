---
version: 1
slug: "laundrypets-features-home-homeview-swift"
primary_target: "LaundryPets/Features/Home/HomeView.swift"
related_targets: ["LaundryPets/App/AppRootView.swift"]
---

# Home Surface Brief

## Scope and mode

Operate mode for the primary iPhone home surface and its active-cycle variant. The screen must make the selected pet, current care condition, next laundry action, and active-stage timing understandable in one glance.

## Audience, task, and action

The user is checking laundry between other household tasks, sometimes with only one hand and only a few seconds. The primary action is either starting the selected pet's routine or completing/advancing its current stage. Switching pets is secondary and disappears visually when only one pet exists.

## Chosen direction

**Domestic Weather Station — Pet Horizon.** The selected pet inhabits a wide screen-printed textile landscape whose conditions reflect its care state. A forecast band translates the character metaphor into plain status copy. The primary action sits immediately below the horizon, followed by a compact stage route and recent-care summary.

Approved composition: `.impeccable/mocks/pet-horizon.png` (`.impeccable/mocks/pet-horizon.json` records delegated approval).

Memorable moment: completing the final routine stage clears the care weather, lifts the horizon into bright day, and lets the companion settle into the freshly laundered scene. With Reduce Motion enabled, the same state change is a calm crossfade plus haptic confirmation.

## Implementation fidelity inventory

| Element | Compositional commitment | Medium |
| --- | --- | --- |
| Navigation | Native safe-area top bar; product identity leads and settings remains secondary | SwiftUI toolbar/navigation APIs with SF Symbols |
| Pet hero | Roughly half the initial viewport; character is unmistakably the focal object | Generated raster character asset over a generated raster textile habitat layer |
| Care weather | State changes the dominant sky field and a small set of atmospheric motifs without hiding status | SwiftUI semantic color fields and authored vector motifs; raster texture remains confined to illustration layers |
| Forecast band | Full-width translation layer between emotion and action | Semantic SwiftUI layout with real localized text and a code-native state symbol |
| Primary action | Full-width sun-yellow action directly under the hero, minimum 54-point height | Native SwiftUI Button with semantic text, SF Symbol, and accessible progress/busy states |
| Routine route | Three or more connected stages, current state emphasized by fill, shape, and label | SwiftUI Shape/Canvas plus semantic step labels; never rasterized |
| Timer | Large monospaced remaining time beside the current-stage verb | Native Text with `.monospacedDigit()` and accessibility time value |
| History summary | One quiet row before the lower edge; opens the full history surface | Native NavigationLink/list-row semantics |
| Multi-pet switcher | Small, contextual menu/control; absent when there is only one pet | Native Menu or sheet selector, never an empty carousel |
| Type | SF system text styles throughout; display character comes from weight, scale, and composition | Dynamic Type-aware native typography |
| Corners and elevation | Broad illustration fields meet edge-to-edge; only actions, sheets, and compact status controls receive continuous corners; UI uses no decorative shadow stack | SwiftUI containers and system materials where platform-appropriate |
| Dividers and line work | Deep-ink 1.5–2 point authored illustration lines; system separators for settings/history | SwiftUI shapes and semantic separators |
| Motion | One orchestrated weather-to-care transition plus subtle character response | SwiftUI animation keyed to durable state; crossfade under Reduce Motion |

## Constraints

- Preserve native iOS navigation, sheets, back gestures, controls, and 44-point touch targets.
- Dynamic Type may increase vertical scroll but may not obscure status or the primary action.
- Dark Mode becomes a moonlit version of the same weather station rather than an inverted afterthought.
- No generic dashboard grid, floating-glass card stack, punitive alert color, or decoration that resembles progress currency.
- Illustration never becomes the sole carrier of task state; every state has plain text and VoiceOver output.

## Unresolved decisions

None that block implementation. Exact character-state crop boundaries and final asset dimensions will be established by the production asset manifest.
