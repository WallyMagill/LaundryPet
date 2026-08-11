---
name: Laundry Pets
description: A calm domestic weather station where caring for a textile companion makes the next laundry step unmistakable.
colors:
  accent-light: "#1669A9"
  accent-dark: "#70C2FF"
  action-ink: "#14304D"
  ink-light: "#14304D"
  ink-dark: "#EAF4FA"
  secondary-ink-light: "#5F666C"
  secondary-ink-dark: "#BCCCD6"
  horizon-detail-light: "#082033"
  horizon-detail-dark: "#DEEBF2"
  sky-light: "#298FD3"
  sky-dark: "#0C314C"
  deep-sky-light: "#1669A9"
  deep-sky-dark: "#082033"
  sun-light: "#FFC737"
  sun-dark: "#FFD354"
  cloud-light: "#FAF9F5"
  cloud-dark: "#DEEBF2"
  canvas-light: "#F8F9F7"
  canvas-dark: "#0B161F"
  secondary-canvas-light: "#EBF2F4"
  secondary-canvas-dark: "#162733"
  destructive-light: "#B22D28"
  destructive-dark: "#FF9B8B"
typography:
  display:
    fontFamily: "SF Pro, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "28pt"
    fontWeight: 700
  title:
    fontFamily: "SF Pro, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "22pt"
    fontWeight: 700
  headline:
    fontFamily: "SF Pro, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "17pt"
    fontWeight: 600
  body:
    fontFamily: "SF Pro, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "17pt"
    fontWeight: 400
  supporting:
    fontFamily: "SF Pro, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "15pt"
    fontWeight: 400
  timer:
    fontFamily: "SF Pro, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "20pt"
    fontWeight: 700
    fontFeature: "tabular-nums"
rounded:
  compact: "12pt"
  standard: "16pt"
spacing:
  compact: "8pt"
  small: "12pt"
  medium: "16pt"
  standard: "20pt"
  generous: "24pt"
components:
  button-primary-light:
    backgroundColor: "{colors.sun-light}"
    textColor: "{colors.action-ink}"
    typography: "{typography.headline}"
    rounded: "{rounded.standard}"
    padding: "0 20pt"
    height: "56pt"
  button-primary-dark:
    backgroundColor: "{colors.sun-dark}"
    textColor: "{colors.action-ink}"
    typography: "{typography.headline}"
    rounded: "{rounded.standard}"
    padding: "0 20pt"
    height: "56pt"
  button-secondary-light:
    backgroundColor: "{colors.secondary-canvas-light}"
    textColor: "{colors.ink-light}"
    typography: "{typography.headline}"
    rounded: "{rounded.standard}"
    padding: "0 18pt"
    height: "52pt"
  button-secondary-dark:
    backgroundColor: "{colors.secondary-canvas-dark}"
    textColor: "{colors.ink-dark}"
    typography: "{typography.headline}"
    rounded: "{rounded.standard}"
    padding: "0 18pt"
    height: "52pt"
  status-band-light:
    backgroundColor: "{colors.deep-sky-light}"
    textColor: "{colors.cloud-light}"
    padding: "16pt 20pt"
  status-band-dark:
    backgroundColor: "{colors.deep-sky-dark}"
    textColor: "{colors.cloud-dark}"
    padding: "16pt 20pt"
---

# Design System: Laundry Pets

**Last Updated:** 2026-08-11

## Overview

**Creative North Star: “Domestic Weather Station — Pet Horizon”**

Laundry Pets turns a recurring laundry responsibility into a tactile textile companion living inside a changing care-weather scene. The design is warm and authored, but the interaction model remains unmistakably native iOS: one companion owns the Home screen, one next action has visual priority, and practical task language always explains what the illustration means.

The visual world combines screen-printed household textures, open sky fields, deep navy line work, and a restrained sun-yellow action color. It is charming for adults without becoming childish, frantic, or game-like. Delight appears at moments of comprehension and completion; it never competes with the timer, the next physical action, or system accessibility behavior.

The implementation authority is [LaundryTheme.swift](LaundryPets/DesignSystem/LaundryTheme.swift), [WeatherScene.swift](LaundryPets/DesignSystem/WeatherScene.swift), and the current feature views. Product and art constraints live in [PRODUCT.md](PRODUCT.md), [CHARACTER_BIBLE.md](CHARACTER_BIBLE.md), [ASSET_MANIFEST.md](ASSET_MANIFEST.md), and the approved [Home surface brief](.impeccable/surfaces/laundrypets-features-home-homeview-swift.md). Generated-asset provenance lives in [PRODUCTION_EVIDENCE.md](.impeccable/assets/PRODUCTION_EVIDENCE.md).

**Key Characteristics:**

- One cared-for companion, never a dashboard of equal cards.
- Care weather as atmosphere; plain status text as meaning.
- Native SwiftUI navigation, forms, controls, sheets, and semantics.
- Flat tonal layering with tactile illustration instead of decorative elevation.
- A limited cloud-white, sky-blue, deep-navy, and sun-yellow palette.
- Calm recovery and celebration, with no punishment or shame.

## Colors

The palette is a moonlight-capable household sky: blue establishes place and interaction, yellow marks the one important action, cloud tones keep the scene soft, and navy carries durable contrast. Every custom role has an explicit Light and Dark appearance where needed; do not derive a Dark Mode by mechanically inverting the Light Mode.

### Primary

- **Working Sky:** `accent-light` and `accent-dark` tint native links, selections, progress, completed routes, and tab selection. Accent is functional, not ambient decoration.
- **Sunlit Action:** `sun-light` and `sun-dark` fill the primary action and the current-stage marker. `action-ink` is the stable foreground on both appearances.

### Secondary

- **Care Weather:** `sky-light`/`sky-dark` and `deep-sky-light`/`deep-sky-dark` form the Pet Horizon and forecast band. The darker field translates the illustrated state into a legible status zone.
- **Cloud Cloth:** `cloud-light` and `cloud-dark` carry high-contrast text and atmospheric motifs over weather fields.

### Neutral

- **Household Canvas:** `canvas-light` and `canvas-dark` are the open app and onboarding grounds.
- **Folded Surface:** `secondary-canvas-light` and `secondary-canvas-dark` back secondary actions and inactive route markers.
- **Deep Ink:** `ink-light` and `ink-dark` carry primary text and authored line work.
- **Quiet Ink:** `secondary-ink-light` and `secondary-ink-dark` carry supporting copy, values, and inactive states while preserving readable contrast.
- **Horizon Detail:** `horizon-detail-light` and `horizon-detail-dark` preserve secondary pet-identification text inside the sky scene.
- **Safe Destructive:** `destructive-light` and `destructive-dark` are reserved for explicit end/delete actions and never represent care state.

**The One Sun Rule.** Sun yellow belongs to the current physical action or current route position. Its scarcity creates hierarchy.

**The No Punitive Weather Rule.** Due and awaiting states may darken the sky, but red, dirt, sickness, tears, and danger styling never communicate overdue laundry.

## Typography

Laundry Pets uses Apple system text styles throughout. The frontmatter point sizes describe the default scale only; the implementation must continue using semantic SwiftUI styles so every role follows Dynamic Type.

- **Display:** bold system title for the onboarding promise and rare high-emphasis moments.
- **Title:** bold `title2` for companion names, welcome/status anchors, and compact hero headings.
- **Headline:** semibold `headline` for primary actions, section anchors, and status titles.
- **Body:** regular `body` for explanations and form content.
- **Supporting:** `subheadline`, `caption`, and `caption2` for timing detail, summaries, and metadata; use the quiet-ink roles rather than opacity alone.
- **Timer:** bold `title3` with monospaced digits. VoiceOver receives a natural-language duration rather than the visual clock string.

Copy is plain, specific, and encouraging. Prefer “ready,” “next step,” “care,” “finished,” and “back in rhythm.” Name the physical laundry action even when the companion metaphor is present. Ended cycles are “ended early,” not failures. Never use death, neglect, punishment, pleading, guilt, streak loss, or fabricated urgency.

**The Metaphor Plus Meaning Rule.** A pet expression may set the mood, but visible copy and accessibility output must independently explain the laundry state and next action.

## Layout

The app is an iPhone-first portrait experience built on a three-tab `TabView`:

1. **Home** is the operating surface: native title and Add Pet action, Pet Horizon, forecast/status band, one primary action, routine route, then a quiet History summary.
2. **History** is a grouped native list: aggregate progress first, month-grouped loads second, and a sheet-based detail view for timing and steps.
3. **Settings** is a native form: notification permission and reminder controls, feedback, appearance, privacy/about, then destructive data controls.

Onboarding is a full-screen `NavigationStack`: optional welcome, companion identity, care cadence, routine, and notifications. The four setup steps show native progress, preserve Back behavior, and keep a full-width primary action in a bottom safe-area inset. Pet editing, pet management, routine editing, History detail, Privacy, and About remain native navigation or sheet journeys rather than parallel custom shells.

Home uses an edge-to-edge weather field and a standard 20-point horizontal content inset below it. Its horizon has a minimum height of 370 points when settled/due/celebrating and 285 points during timing/awaiting action; accessibility Dynamic Type uses 320 points with a smaller 190-point character ceiling. Standard character ceilings are 300 points at rest and 220 points in active compact states. Treat these values as current composition constraints, not permission to crop individual assets.

All primary screens scroll vertically. Dynamic Type may increase height but may not hide status or the next action. The routine route uses `ViewThatFits`: a connected horizontal route when labels fit and a full-width vertical route when they do not. Segmented responsibility selection becomes an inline picker at accessibility sizes. The onboarding content is centered up to 620 points while remaining safe-area aware.

**The First-Glance Rule.** The selected companion, care state, next physical action, and active timer must be understandable before secondary progress or settings affordances.

**The One-Pet-Is-Complete Rule.** With one pet, show a direct Manage Pet affordance. Only show the pet-selection menu when multiple pets exist; never render an empty carousel or collection placeholder.

## Elevation & Depth

The system is flat and tonal. Weather, forecast band, canvas, list grouping, and native bars establish depth through adjacent color fields, scale, and clipping—not shadow stacks. Broad illustration fields meet their container edges. Native materials are limited to system bars and the compact blocking progress overlay used while a form mutation is in flight.

**The Flat-by-Default Rule.** Do not add decorative card shadows, glass panels, floating metric tiles, or layered dashboard chrome. A new surface should first use native grouping, spacing, and tonal separation.

## Shapes

The recurring control shape is a broad continuous 16-point rounded rectangle. Compact overlays use a 12-point continuous radius. Stage markers and the sun are circles; cloud clusters are soft authored vectors; Tumble supplies the organic silhouette. System forms, lists, alerts, confirmation dialogs, menus, and sheets retain platform geometry.

Touch targets are at least 44 points. Primary actions are 56 points high; secondary full-width actions are 52 points high. Illustration may be clipped to its scene, but the five Tumble states must use one consistent `scaledToFit` frame family and baseline rather than per-state crops.

**The Native Outside, Textile Inside Rule.** Custom silhouettes belong inside the Pet Horizon and generated art. Navigation and task controls retain recognizable iOS shapes and behavior.

## Components

### Pet Horizon and care-weather state

`WeatherScene` is the signature component. It layers an adaptive sky field, the edge-safe `TextileHabitat` tile at 16% opacity, a sun disk, code-native cloud clusters, and one semantic content layer. Atmospheric imagery is accessibility-hidden; the selected pet, laundry responsibility, and visible status form the accessible summary.

| Care state | Character asset | Weather | Status symbol | Interaction contract |
| --- | --- | --- | --- | --- |
| Settled | `TumbleSettled` | Clear | `sun.max.fill` | Calm/default state; shows the next due date or that care can start whenever needed. |
| Due | `TumbleDue` | Overcast | `cloud.sun.fill` | Mildly attentive, never distressed; offers the routine’s first physical action. |
| Timing | `TumbleTiming` | Breezy | `timer` | Shows a live monospaced countdown; the timer runs from its saved deadline, while Add 10 Minutes and Cancel remain secondary. |
| Awaiting action | `TumbleAwaiting` | Overcast | `bell.badge.fill` | Covers a ready manual/timed step and a finished timer; the primary action advances to the next physical step or finishes the cycle. |
| Celebrating | `TumbleCelebrating` | Clear | `sparkles` | Persists for the first 15 minutes after completion with “Back in rhythm” copy and a warm success response. |

State comes from `HomeScreenPresentation` and durable cycle facts. Never infer it from a view-local animation, elapsed frame time, or which screen happens to be open.

### Forecast/status band

The full-width deep-sky band is the translation layer between emotion and action. It contains a state symbol, a short status title, plain detail, and the countdown when one exists. Text wraps vertically; the countdown preserves layout priority. Do not replace the band with a floating card or let illustration become the only state signal.

### Primary and secondary actions

The primary action is a full-width sun-yellow button with deep action ink, headline type, a 16-point continuous radius, and a 56-point minimum height. Only one appears in the operating hierarchy. Disabled state lowers the fill to 45% and blocks duplicate mutations; in-flight work adds visible progress and an accessibility announcement.

Secondary actions use folded-surface fill, ink text, and a 52-point minimum height. Inline utilities such as Add 10 Minutes and Cancel Cycle remain subordinate. Destructive actions use the explicit destructive role and a native confirmation with consequences stated in plain language.

### Routine route

The route uses SF Symbols, text labels, and shape as redundant state cues. Completed steps use a checkmark with an accent connector; the current step uses a sun-yellow circular marker and “Now”; upcoming steps remain neutral and say “Next.” Each step exposes title, duration when present, and semantic status to VoiceOver. Connections are authored SwiftUI shapes, never raster art.

### Forms, lists, and navigation

Use native `Form`, inset-grouped `List`, `NavigationStack`, `TabView`, `Picker`, `Toggle`, `LabeledContent`, toolbars, alerts, menus, and confirmation dialogs. Section headers and footers use quiet ink with real wrapping. Selection requires a checkmark plus an accessibility value, not color alone. Validation belongs in an explicit “Needs attention” section; save/delete mutations disable the underlying form and expose a compact progress overlay.

Loading, empty, permission-denied, and persistence-recovery states are designed states. Prefer `ProgressView`, `ContentUnavailableView`, and `RecoveryStateView` with a direct retry or safe reset action. Notifications are optional; denial must never block setup or timer reconciliation.

### Motion and haptics

- Weather changes are keyed to care conditions. Standard motion crossfades with a subtle bottom-anchored scale from 0.985 over 0.42 seconds. Reduce Motion uses an opacity-only 0.20-second transition.
- Character assets crossfade with a restrained 0.98 scale over 0.32 seconds. Reduce Motion uses opacity only over 0.20 seconds.
- Primary-button press feedback scales to 0.985 over 0.16 seconds; Reduce Motion removes the spatial change and retains opacity feedback.
- Onboarding step changes use a 0.24-second ease-out; Reduce Motion removes that animation.
- Tumble never loops continuously for decoration. Completion is one state transition, not a confetti system layered over the raster asset.
- Haptics are optional and independent of Reduce Motion: soft impact starts a cycle, light impact advances a step, success feedback completes a cycle, and selection feedback confirms small changes.

### Accessibility and responsive behavior

- Use semantic Dynamic Type styles; do not freeze the frontmatter’s default point sizes in views.
- Preserve 44-point minimum targets and native hit areas, scrolling, back gestures, and sheet behavior.
- Hide decorative raster/vector layers from VoiceOver. Combine visible pet/status content into concise labels and expose hints only where the action is not obvious.
- Announce async progress, reconciled status changes, notification-permission results, and completion. Post screen-change notifications after onboarding and History state changes.
- Expose the timer as “Time remaining” plus a natural-language duration and mark it as frequently updating.
- Communicate every state with text, symbol/shape, and accessible output; never rely on hue, weather, pose, or haptic alone.
- Keep Light and Dark appearance contrast roles intact. Do not replace quiet-ink tokens with arbitrary opacity on system secondary text.

### Copy and localization

All user-facing text remains code-native and localization-ready; generated images contain no words. Interpolated companion, routine, status, date, and duration strings use localized formatting. Keep labels short enough to scan but allow multiline wrapping. The companion metaphor can make the message warmer, never less literal.

### Asset usage

Use the five named Tumble alpha PNGs only for their mapped care states. `TumbleSettled` also anchors the empty Home and About surfaces. `OnboardingCare` belongs to the welcome narrative, and `TextileHabitat` belongs inside the weather illustration layer. Default, dark, and tinted app icons remain separate compositions rather than state-asset crops.

Keep status text, timers, route geometry, controls, dividers, and SF Symbols native. Do not bake copy, notification content, appliance imagery, or additional interface chrome into raster assets. Preserve Tumble’s identity invariants and common frame; new states require an update to the character bible and asset manifest, not a one-off prompt.

## Do's and Don'ts

### Do

- **Do** preserve the Home hierarchy: companion, status, action, route, then progress.
- **Do** derive visible care state from durable domain presentation and make timers reconcile from absolute deadlines.
- **Do** use the adaptive semantic roles in `LaundryTheme`; add Light and Dark values together when introducing a new role.
- **Do** keep one-pet use emotionally and functionally complete while letting multiple pets remain contextual.
- **Do** use native iOS containers and controls for secondary surfaces, forms, permissions, and destructive confirmation.
- **Do** verify every new layout at accessibility Dynamic Type, in both appearances, with VoiceOver and Reduce Motion behavior considered.
- **Do** keep generated art coherent with Tumble’s bible and record production assets in the manifest and evidence log.

### Don't

- **Don't** turn Home into a card dashboard, pet collection grid, currency loop, or generic streak-reward screen.
- **Don't** use red weather, tears, sickness, dirt, death, shame, pleading, or loss aversion to motivate laundry.
- **Don't** introduce decorative continuous animation, parallax, bounce, or spatial Reduce Motion fallbacks.
- **Don't** make an illustration, color, countdown glyph, or haptic the sole carrier of task state.
- **Don't** crop Tumble states independently, place text in generated images, or substitute unrelated one-off character art.
- **Don't** hide permission denial, persistence errors, loading, or empty data behind silent fallbacks.
- **Don't** add accounts, analytics, advertising, subscription, cloud-sync, or network-service UI to the first-release design without a separate product decision.
