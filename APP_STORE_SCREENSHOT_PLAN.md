# Laundry Pets 1.0 — App Store Screenshot Plan

**Last updated:** 2026-08-11

**Scope:** English (U.S.), iPhone-only, portrait-only first release

**Status:** Capture specification; no submission assets have been produced

This is the execution plan for the final App Store screenshot set. It derives the
story and claims from [PRODUCT.md](PRODUCT.md), the visual rules from
[DESIGN.md](DESIGN.md), and the implemented states and fixtures from the app
source. It does not authorize capture, upload, TestFlight distribution, or App
Review submission.

> **Project hard stop:** Screenshots from the current working tree, a Debug
> build, UI tests, or a seeded test fixture are evidence and rehearsal material
> only. Do not submit them. Final assets must be recaptured from a frozen 1.0
> candidate, with the same candidate commit, version, build number,
> localization, asset catalog, and Release configuration used to create the
> signed archive. Any visible UI, copy, or asset change invalidates the set.
> This exact-candidate requirement is Laundry Pets' internal evidence policy;
> Apple separately requires accurate screenshots that show the app in use and
> satisfy its content and technical specifications.

## Delivery Format and Device Strategy

Apple's [current screenshot specification](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)
was checked on 2026-08-11. It allows one to ten `.jpeg`, `.jpg`, or `.png`
screenshots and does not allow alpha channels or transparency. For a 6.9-inch
iPhone portrait set, Apple currently accepts `1260 × 2736`, `1290 × 2796`, or
`1320 × 2868` pixels. Apple's table identifies a 6.5-inch set as required only
when a 6.9-inch set is not supplied. One 6.9-inch set is sufficient for this
iPhone-only app when its interface is the same across sizes; App Store Connect
may scale it for smaller devices. Recheck the linked primary source and Apple’s
[upload workflow](https://developer.apple.com/help/app-store-connect/manage-app-information/upload-app-previews-and-screenshots/)
in the capture session because App Store Connect requirements can change.

Apple does not state that screenshots must be captured from the signed archive
itself. It does require screenshots and metadata to accurately reflect the
app's core experience, and it permits explanatory overlays when the screenshot
still shows the app in use. The stronger Laundry Pets rule is to recreate every
state in a Release build from the same frozen source/version/build as the signed
archive, then reconcile the visible resources and settings. Keep this
project-level traceability rule labeled as such during review.

Use this device matrix:

| Use | Device | Requirement |
| --- | --- | --- |
| Primary submission set | iPhone 16 Pro Max, portrait | Capture every ordered shot at its native `1320 × 2868` 6.9-inch size. Validate the exported pixel dimensions against Apple's accepted list. |
| Largest-layout acceptance | iPhone 16 Pro Max, portrait | Inspect every source screen at default text and Accessibility XXXL before final export. |
| Smallest-layout acceptance | iPhone SE (3rd generation), portrait | Inspect every source screen at `750 × 1334`; this is QA evidence, not a second submission set unless the release owner deliberately approves it. |
| Dark appearance acceptance | Both devices above | Rehearse all states in Dark appearance even though the recommended primary listing set is Light appearance for visual continuity. |

Current simulator layout rehearsal is **PASS** on the smallest and largest
supported layouts. Full UI suites passed 9/9 on both iPhone SE (3rd generation)
and iPhone 16 Pro Max during the final remediation, and the current-source AX5
long-content journey passed 1/1 on both in
`/private/tmp/LaundryPets-DeviceExtreme-SE3-Final-PostAX3-20260811.xcresult`
and
`/private/tmp/LaundryPets-DeviceExtreme-16ProMax-Final-PostAX3-20260811.xcresult`.
Independent visual inspection passed default Light, default Dark,
Accessibility XXXL timing, and standard/Accessibility long-content layouts on
both devices. This is layout QA evidence, not the final App Store screenshot set
and not physical-device acceptance.

The later conditional privacy/support-link seam also passed security and
accessibility re-audit. Its conditional rows passed 1/1 on iPhone SE
(3rd generation) at Large in
`/private/tmp/LaundryPets-SE3-ExternalLinks-Large-20260811.xcresult` and 1/1 at
Accessibility XXXL in
`/private/tmp/LaundryPets-SE3-ExternalLinks-AXXXL-20260811.xcresult`. Both
assertion-based tests scroll to the rows and verify labels, semantics, and
reachability without activating either link or launching a browser. They do
not supply visual screenshot evidence; a native screenshot-positioning attempt
timed out and is non-blocking for these assertions. The PrivacyFinal Release
archive intentionally has blank privacy/support URL keys, so neither link is
present in the current Release UI; this focused evidence does not prove a live
page, physical-device opening, or final screenshot readiness.

The app is iPhone-only, so do not create iPad screenshots. As a Laundry Pets
submission-design policy, keep one orientation, appearance, locale, editorial
grid, and export size throughout the submitted set. Use the native status bar
produced by the capture device; omit fake status bars, device frames, App Store
badges, prices, ratings, and notification banners. These are project choices,
not assertions that Apple universally bans every device frame or marketing
overlay.

## Frozen-Candidate Capture Record

Complete this record before the first final capture. If any value changes,
discard the final exports and start again.

| Field | Required value |
| --- | --- |
| Candidate commit | `[REQUIRED: frozen commit SHA]` |
| Archive path and archive UUID | `[REQUIRED]` |
| Marketing version / build | `1.0 / [REQUIRED: unused final build number]` |
| Bundle identifier | `dev.waltermagill.LaundryPets` |
| Xcode version | `[REQUIRED]` |
| Capture device / OS | `[REQUIRED]` |
| Locale / region / clock | `English (U.S.) / [REQUIRED] / [REQUIRED]` |
| Appearance / text size | `Light / default` |
| Source-capture directory | `[REQUIRED: immutable local path]` |
| Export directory and hashes | `[REQUIRED: immutable local path plus SHA-256 list]` |
| Operator / capture date | `[REQUIRED]` |

If capture uses a Release simulator build rather than the archived device
binary, record that distinction. The simulator build and signed archive must
come from the same frozen commit and version/build, and their visible resources,
localizations, Info.plist values, and build settings must be reconciled before
the screenshots can pass the release gate.

## Canonical Data and State Rules

- Use only the fictional canonical companion names **Tumble** and, for the
  optional multi-companion shot, **Linen**. Do not show an owner name, contact
  detail, location, or any other real personal data.
- Use the built-in responsibilities **Everyday clothes**, **Towels**, and
  **Sheets**. Do not enter custom text that could be mistaken for user data.
- Decline or defer notification permission during setup unless a shot explicitly
  needs the authorized state. No final shot needs the system permission alert.
- Start each independent recipe from a clean install or from **Delete All Laundry
  Data**, then verify the expected empty state. Do not use migrated personal data.
- Keep the Home screen scrolled to the top unless a recipe says otherwise. Hide
  the keyboard, menus, alerts, confirmation dialogs, loading overlays, test
  controls, and pointer/focus indicators before capture.
- A timer screenshot must show a real deadline created by the frozen Release
  build. Do not edit countdown text or composite one state over another.
- A completed-load date and elapsed duration must be the real values created
  during the capture session. Do not rewrite them for visual neatness.

## Recommended Seven-Shot Story

The first three images must communicate the product without relying on the
viewer opening the remaining images. Editorial copy below is candidate overlay
copy, not yet approved artwork. It may sit in an opaque, high-contrast header
area that does not cover or imitate the app UI. The in-app screenshot must remain
the dominant content.

### 1. Meet a laundry companion

| Item | Specification |
| --- | --- |
| Screen/state | Fresh-install welcome screen titled **Laundry Pets**, with `OnboardingCare`, **A companion for the laundry you keep up with**, and **Meet Your Companion** visible. |
| Exact setup | Uninstall the prior build and install the frozen Release candidate. Launch in English (U.S.) and stop before tapping **Skip Intro** or **Meet Your Companion**. Do not trigger notification permission. |
| Purpose | Establish the “Tamagotchi for clothes” idea immediately, before explaining mechanics. |
| Candidate headline | **Meet a companion for your laundry** |
| Candidate support | **Turn towels, sheets, or everyday clothes into a small act of care.** |
| Claim boundary | “Companion” and supported laundry categories are implemented. Do not call the app a game, virtual pet collection, or health product. |

### 2. One pet, one clear next step

| Item | Specification |
| --- | --- |
| Screen/state | Settled one-companion Home at the top, showing Tumble, **Everyday clothes**, the clear-weather horizon, **Ready when you are**, **Start wash**, and the routine route. |
| Exact setup | On a clean install, create **Tumble** for **Everyday clothes**; choose **As needed** and **Wash, dry, put away**; do not request notifications; finish setup. Do not start the cycle. |
| Purpose | Show that one pet is a complete, calm experience—not a collection dashboard. |
| Candidate headline | **One companion. One clear next step.** |
| Candidate support | **Start a load whenever this laundry needs care.** |
| Claim boundary | Do not imply that the app detects laundry or starts appliances. The user starts and confirms every physical action. |

### 3. A timer that keeps its place

| Item | Specification |
| --- | --- |
| Screen/state | Active Home timer showing **Wash in progress**, the live countdown, **Add 10 Minutes**, **Cancel Cycle**, and Wash as the current route step. |
| Exact setup | From a clean one-pet state, create **Tumble** for **Sheets** with **As needed** and the built-in **Wash, dry, put away** routine. Finish setup, tap **Start wash**, wait for the first stable countdown tick, and capture before scrolling. |
| Purpose | Demonstrate the practical timer at the center of the care loop. |
| Candidate headline | **Timers keep their place** |
| Candidate support | **Saved finish times stay reliable when you leave and come back.** |
| Claim boundary | This is a saved-deadline/local-restoration claim, not a guarantee about appliance behavior, notification delivery, or background execution. |

### 4. Know exactly what comes next

| Item | Specification |
| --- | --- |
| Screen/state | Awaiting-action Home showing **Wash is ready**, **Move the laundry to dry**, **Move to dry**, and redundant completed/current/upcoming route cues. |
| Exact setup | On a clean install, create **Tumble** for **Towels**, **As needed**, with a custom routine named **Quick Care**: Wash timed for 1 minute, Dry set to manual confirmation, and Put away set to manual confirmation. Finish setup without requesting notifications, start the wash, wait for the real deadline, then foreground or relaunch the app and let it reconcile before capture. |
| Purpose | Show that the timer resolves into an understandable physical action rather than a generic alarm. |
| Candidate headline | **Always know the next step** |
| Candidate support | **Wash, dry, and put away—one clear action at a time.** |
| Claim boundary | Keep the exact route shown in the app. Do not claim automation, appliance control, or guaranteed notification delivery. |

### 5. Finish with a little delight

| Item | Specification |
| --- | --- |
| Screen/state | Celebrating Home showing `TumbleCelebrating`, **Back in rhythm**, and **A full routine is finished. Tumble is looking bright.** |
| Exact setup | Continue the **Quick Care** fixture from shot 4. Tap **Move to dry**, **Mark dry done**, then **Mark put away done**. Capture within 15 minutes of completion, before starting another cycle. |
| Purpose | Communicate the warm reward without shame, streak pressure, confetti, or punishment. |
| Candidate headline | **A gentle reward for finishing** |
| Candidate support | **Every completed routine brings your companion back into rhythm.** |
| Claim boundary | Do not imply health, financial, environmental, or real-world cleaning outcomes. Do not use guilt, death, urgency, or loss language. |

### 6. See your laundry rhythm

| Item | Specification |
| --- | --- |
| Screen/state | History immediately after shot 5, showing **At a glance**, one completed load, the care streak, and the completed **Towels** entry. |
| Exact setup | Continue shot 5 without changing data. Tap the **History** tab and wait for the list to settle. Keep the newest completed entry and its real date/duration visible. |
| Purpose | Show durable progress and the payoff for completing the whole routine. |
| Candidate headline | **Build a gentle laundry rhythm** |
| Candidate support | **Finished routines stay in your on-device history.** |
| Claim boundary | “History” means local app history. Do not imply cloud backup, cross-device sync, analytics, social comparison, or a guaranteed behavioral result. |

### 7. Private by design

| Item | Specification |
| --- | --- |
| Screen/state | Settings → Privacy, with **Your data** and as much of **At a glance** as fits naturally: Account **Not required**, Analytics **None**, Advertising **None**, and Cloud sync **Not included**. The configured **View full privacy policy** row may sit below the visible crop, but it must exist and work elsewhere on the same release page. |
| Exact setup | Use the frozen Release candidate configured with the same live privacy-policy URL entered in App Store Connect. Open **Settings**, then **Privacy**, verify **View full privacy policy** opens the published page, return to the app, and use a natural scroll position for capture. Do not splice separate scroll positions into one image. |
| Purpose | Resolve privacy concerns with the product’s actual in-app disclosure. |
| Candidate headline | **Private by design** |
| Candidate support | **No account, ads, analytics, or required network connection.** |
| Claim boundary | This shot cannot pass until the final archive/SDK inventory, privacy manifest, App Store privacy answers, and owner attestation agree. The conditional link seam is implemented, but the PrivacyFinal archive intentionally leaves both URL keys empty and therefore shows no policy link. Publish the real page, configure the Release URL, enter the same destination in App Store Connect, test it on device, and recapture from the new signed frozen candidate. The screenshot cannot substitute for the live in-app link. If any app-operated network service or telemetry is added, remove or rewrite this shot. |

## Optional Replacement Shot: Distinct Laundry Responsibilities

Use this only if the release owner prefers multi-companion flexibility over the
privacy shot; do not let it weaken the intentional one-pet story in shots 1–3.

| Item | Specification |
| --- | --- |
| Screen/state | Settings → Companions showing **Tumble / Towels** and **Linen / Sheets** together, with no swipe actions or dialogs open. |
| Exact setup | Create Tumble for Towels first. Add **Linen** for **Sheets**, choose **As needed** and **Wash, hang dry, put away**, then open the Companions list. Do not start a cycle. |
| Candidate headline | **A companion for each responsibility** |
| Candidate support | **Keep towels, sheets, or someone’s laundry separate when that helps.** |
| Claim boundary | Do not imply that users need multiple pets. One companion remains a complete experience. |

## Debug Fixtures for Rehearsal Only

The Debug-only fixtures in
[`AppLaunchConfiguration.swift`](LaundryPets/App/AppLaunchConfiguration.swift)
and [`AppModel.swift`](LaundryPets/Application/AppModel.swift) make composition
reviews repeatable. They are not valid final-capture inputs because Release
compiles the scenario parsing out.

| Rehearsal state | Debug launch arguments | Implemented fixture |
| --- | --- | --- |
| Settled | `-ui-testing -disable-animations -seed-scenario settled` | Tumble / Everyday clothes / weekly preset |
| Due | `-ui-testing -disable-animations -seed-scenario due` | Tumble / Towels / care anchor eight days ago |
| Timing | `-ui-testing -disable-animations -seed-scenario timing` | Tumble / Sheets / active 25-minute wash |
| Awaiting final action | `-ui-testing -disable-animations -seed-scenario cycle` | Tumble / Towels / manual Wash → Put away routine |
| Celebration and history | `-ui-testing -disable-animations -seed-scenario history` | The same manual routine already completed |
| Multiple companions | `-ui-testing -disable-animations -seed-scenario multiple` | Tumble / Towels and Linen / Sheets |
| Long-content layout QA | `-ui-testing -disable-animations -seed-scenario longContent` | Fictional long companion, responsibility, and step names used only to verify compact-width and Accessibility layouts |

`-initial-tab home`, `-initial-tab history`, and `-initial-tab settings` may be
used for Debug rehearsal. Never add a screenshot-only seed, hidden review path,
or launch argument to the submitted target.

## Editorial, Accessibility, and Privacy Constraints

- Use candidate overlay copy verbatim or route changes back through
  [APP_STORE_METADATA.md](APP_STORE_METADATA.md). Every claim must be provable
  from the exact frozen archive, not merely intended in PRODUCT.md.
- Keep overlays brief, high contrast, and legible when the store image is shown
  as a thumbnail. Do not place text inside generated character art or obscure
  native controls, status, countdowns, or route cues.
- Preserve the app’s native text/symbol/shape redundancy. Do not crop away the
  status title or primary action and leave the character pose as the only state
  signal.
- The submitted set should use default Dynamic Type for consistent composition.
  Separately pass the same screens at Accessibility XXXL on the smallest and
  largest supported iPhones; marketing screenshots do not replace that gate.
- Use Light appearance for the recommended coherent set. Dark appearance and
  Reduce Motion still require release acceptance even if they are not pictured.
- Do not show keyboard suggestions, notification contents, real contacts,
  personal calendar data, device names, Apple IDs, carrier details, or other
  unrelated private information.
- Use only art and copy present in the frozen candidate. Do not invent a second
  character, costume, room, animation, feature, badge, or appliance integration
  in the marketing composition.
- Avoid superlatives and guarantees such as “never miss a load,” “always on
  time,” “best,” “effortless,” or “proven habit builder.”

## Capture and Validation Checklist

### Before capture

- [ ] Candidate commit is frozen and repository hygiene passes.
- [ ] Signed archive exists from that commit; version/build and bundle ID match
  the capture build.
- [ ] Public privacy-policy URL is live, the exact app has an easily accessible
  link to it, and the link was tested on the capture device.
- [ ] Public support URL has actual current contact information and was tested
  on the capture device.
- [ ] All applicable release gates in
  [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) are PASS or explicitly stopped.
- [ ] App Store screenshot requirements have been rechecked on Apple’s current
  primary documentation.
- [ ] Capture device is clean, portrait locked, English (U.S.), default Display
  Zoom, default Dynamic Type, Light appearance, and free of personal data.
- [ ] Each recipe has been rehearsed in Debug, then recreated manually in the
  frozen Release build with no seed arguments.
- [ ] Editorial copy and ordering have explicit release-owner approval.
- [ ] Rights are confirmed for the app UI, icons, generated art, screenshots,
  preview material, editorial overlays, fonts, and metadata.

### Per source image

- [ ] Correct companion, responsibility, routine, care state, and tab are visible.
- [ ] Timer/deadline/history values are genuine and internally consistent.
- [ ] No keyboard, menu, alert, permission dialog, loading state, focus ring,
  debug overlay, placeholder, clipping, or transient animation frame is visible.
- [ ] Native status bar is consistent and contains no private information.
- [ ] Important UI is not covered by Dynamic Island, safe-area cropping, or the
  editorial header.
- [ ] Light, Dark, Accessibility XXXL, and Reduce Motion acceptance were checked
  for the source screen even when the submitted image shows only Light/default.

### Per exported image — Laundry Pets design policy

- [ ] Portrait dimensions exactly match one currently accepted 6.9-inch size.
- [ ] Format is PNG, JPEG, or JPG; alpha/transparency is absent.
- [ ] There is no device frame, fake status bar, price, rating, App Store badge,
  notification banner, or unsupported claim.
- [ ] Headline/support copy matches this plan and remains readable at thumbnail
  size without obscuring the app.
- [ ] Color profile and compression preserve gradients, character edges, small
  route labels, and countdown digits without banding or halos.
- [ ] Filename uses the stable order, for example
  `01-meet-companion-1320x2868.png` through
  `07-private-by-design-1320x2868.png`.
- [ ] SHA-256 is recorded in the final asset manifest.

### Set-level release gate

- [ ] There are between one and ten files, all at one accepted size.
- [ ] Ordered set reads coherently as premise → one-pet home → timer → next
  action → celebration → history → privacy.
- [ ] App Store description, privacy answers, review notes, and screenshot claims
  describe the same archived behavior.
- [ ] The Settings → Privacy link opens the same published policy entered in App
  Store Connect; the privacy screenshot does not stand in for that link.
- [ ] Screenshots were reopened after export and visually inspected at full size
  and thumbnail size.
- [ ] Pixel dimensions, format, alpha absence, filenames, and hashes were checked
  mechanically.
- [ ] No source or asset changed after capture.
- [ ] Release owner explicitly approved the final files before upload.
- [ ] Upload remains a separate, externally visible action requiring explicit
  approval.
