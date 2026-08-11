# Laundry Pets Release Checklist

This checklist is the release gate for Laundry Pets 1.0. A passing build or simulator run alone is not release readiness. Every requirement needs direct evidence from the exact candidate commit and archive.

## Status Vocabulary

- **PASS** — direct, current evidence proves the requirement.
- **FAIL** — direct evidence contradicts the requirement.
- **BLOCKED** — the requirement cannot run until a named credential, device, service, or owner action is available.
- **NOT RUN** — no current evidence exists yet.
- **N/A** — the release owner confirmed the requirement does not apply, with a reason.

Record the candidate commit, version, build, Xcode version, test device/simulator, command or inspection path, result bundle/archive path, date, and operator for every executed gate. Never carry a PASS forward after the candidate changes without confirming the evidence remains applicable.

## Candidate Identity

| Item | Required value | Current evidence |
| --- | --- | --- |
| Product | Laundry Pets | PRODUCT.md |
| Bundle identifier | dev.waltermagill.LaundryPets | Xcode build settings |
| Development team | RUNC9Z34R2 | Xcode build settings |
| Marketing version | 1.0 | Xcode build settings |
| Build number | 1 until intentionally incremented | Xcode build settings; App Store uniqueness still unverified |
| Minimum OS | iOS 18.0 | Xcode build settings |
| Devices | iPhone only | Xcode build settings and archive inspection |
| Orientations | Portrait only | Generated Info.plist and device verification |
| Candidate commit | Frozen release commit | **NOT RUN** — `codex/laundry-pets-1.0-release` is a release-branch checkpoint, not the frozen final candidate; owner URLs/metadata, signing, and device/TestFlight inputs remain unresolved |
| Unsigned archive rehearsal | Local packaging evidence | **PASS** — ReleaseCheckpoint Final archive at `/private/tmp/LaundryPets-ReleaseCheckpoint-Final-Unsigned-20260811.xcarchive`; not distributable |
| Archive | Signed distribution archive | **BLOCKED** — no signed archive was created or authorized; the unsigned rehearsal does not satisfy this row |

Current local evidence was recorded on 2026-08-11 with Xcode 26.6 (17F113) and
the iOS 26.5 SDK (`iphoneos26.5`). Since April 28, 2026, Apple requires iOS
uploads to use Xcode 26 or later and the iOS 26 SDK or later, so the local
toolchain meets the current floor. Recheck the requirement before the final
archive.
It proves the working-tree implementation described below; it does not turn that unfrozen
working tree into a distributable candidate.

## A. Local Automated Gates

These gates can run without App Store Connect credentials. Rows remain **NOT RUN** until evidence is attached.

| Status | Requirement | Evidence required |
| --- | --- | --- |
| PASS | Project parses and exposes the shared LaundryPets scheme and test plan | `plutil`, `jq`, `xmllint`, `xcodebuild -list`, and `-showTestPlans` all passed; one shared scheme and `LaundryPets` test plan are visible |
| PASS | Debug app builds for a supported iPhone simulator | The post-fix full-plan command built and launched the Debug app on arm64 iPhone 16 Plus / iOS 18.6 (22G86) |
| PASS | Release app archives without signing | ReleaseCheckpoint Final archive exit 0 at `/private/tmp/LaundryPets-ReleaseCheckpoint-Final-Unsigned-20260811.xcarchive` with signing disabled |
| PASS | Swift 6 complete concurrency succeeds | Resolved settings: Swift 6.0, complete strict concurrency, default MainActor; Debug tests and Release build compile |
| PASS | Unit tests pass under the shared test plan | ReleaseCheckpoint Final: 86 passed, 0 failed, 0 skipped in `/private/tmp/LaundryPets-ReleaseCheckpoint-Final-20260811.xcresult` |
| PASS | UI tests pass serially under the shared test plan | ReleaseCheckpoint Final: 10 passed, 0 failed, 0 skipped in the same result bundle; UI target is serial in `LaundryPets.xctestplan` and CLI parallel testing was disabled |
| PASS | Coverage is collected for the app in Debug tests | ReleaseCheckpoint Final `LaundryPets.app`: 81.76%, 10,566 / 12,923 executable lines |
| PASS | Release builds are not coverage-instrumented | Resolved `CLANG_ENABLE_CODE_COVERAGE=NO`; unsigned Release binary inspected |
| PASS | Debug-only test seams are stripped from Release | Release does not define `DEBUG`; launch parsing, seeded/ephemeral stores, test doubles, `AppModel` seed scenarios, and the transaction failpoint are guarded by `#if DEBUG`. The archived executable contains none of their symbols, UI-test flags, seed arguments, or fixture hosts, and the app bundle contains no test bundle. |
| PASS | Workflow state machine is covered | Presets, custom/manual/timed stages, restoration, cancellation, completion, revisions, and one-active-cycle invariants pass |
| PASS | Timer restoration is deterministic | Deadline/idempotence, wake boundaries, clock rollback, fractional timestamp compatibility, and simultaneous pets pass in the post-fix plan. Earlier five-repeat timer UI stress also passed and remains supplementary, not current-candidate evidence. |
| PASS | Notification reconciliation is covered | Payload validation, semantic actions, stale tokens, authorization, diffing, failure preservation, and 64-request capacity behavior pass |
| PASS | Notification deletion honors local privacy boundaries | Per-companion deletion removes only app-owned delivered notifications with a valid decoded payload for that companion; Delete All removes every app-owned delivered notification, including malformed app-owned data. Both preserve foreign notifications, run after successful durable deletion, and are covered by current regressions. Normal reconciliation clears stale pending requests. |
| PASS | Settings and persistence are covered | Migration/quarantine, save rollback, concurrency, atomic CRUD/start/delete, clean ephemeral launches, and recovery pass |
| PASS | Conditional external-link seam is hardened and deterministic | Strict HTTPS/DNS/IP/port validation passes 14/14 focused unit tests for exact URL parsing and configuration mapping. Conditional presence/absence, labels, accessibility semantics, and reachability pass 2/2 focused UI tests plus 1/1 SE3 Large and 1/1 SE3 Accessibility XXXL tests without activating a link or launching a browser; independent security/accessibility re-audit passes. Actual opening remains future live-URL, physical-device acceptance. |
| PASS | Critical UI journeys are automated | Onboarding, create/edit/delete companion, preset/custom routine, manual/timed completion, history, settings, denial, privacy, conditional external links, corrupt-settings recovery, and compact/AX5 long-content layout pass |
| PASS | Static analysis is clean at the agreed policy level | ReleaseCheckpoint Final Xcode `analyze` exit 0 with DerivedData at `/private/tmp/LaundryPets-ReleaseCheckpoint-Final-Analyze-20260811-DerivedData`; strict SwiftLint reports 0 violations across 69 Swift files |
| NOT RUN | Repository hygiene is clean | The 108-entry overhaul scope is audited and current secret/generated-art scans pass, but final-candidate cleanliness must be rechecked after owner URL/metadata configuration is applied and the exact candidate is frozen |

Recommended baseline commands:

    plutil -lint LaundryPets/PrivacyInfo.xcprivacy LaundryPets.xcodeproj/project.pbxproj
    jq empty LaundryPets/Localizable.xcstrings LaundryPets/InfoPlist.xcstrings LaundryPets.xctestplan
    plutil -convert json -o /dev/null LaundryPets/Localizable.xcstrings
    plutil -convert json -o /dev/null LaundryPets/InfoPlist.xcstrings
    plutil -convert json -o /dev/null LaundryPets.xctestplan
    xmllint --noout LaundryPets.xcodeproj/xcshareddata/xcschemes/LaundryPets.xcscheme
    xcodebuild -project LaundryPets.xcodeproj -scheme LaundryPets -list
    xcodebuild -project LaundryPets.xcodeproj -scheme LaundryPets -showTestPlans
    xcodebuild -project LaundryPets.xcodeproj -scheme LaundryPets -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
    xcodebuild -project LaundryPets.xcodeproj -scheme LaundryPets -configuration Release -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build

Select an installed iPhone simulator for tests and preserve the result bundle:

    xcodebuild -project LaundryPets.xcodeproj -scheme LaundryPets -testPlan LaundryPets -destination 'platform=iOS Simulator,name=<installed iPhone>,OS=<installed version>' -resultBundlePath <unique-path>.xcresult test

## B. Local Artifact and Experience Gates

| Status | Requirement | Evidence required |
| --- | --- | --- |
| PASS | Generated Info.plist is correct | ReleaseCheckpoint Final confirms Laundry Pets, bundle/version/build, iPhone family, portrait-only, iOS 18.0, full-screen, non-exempt encryption false, and the custom privacy/support URL keys. Both URL values are intentionally empty, so no conditional links render. |
| PASS | Privacy manifest is embedded and valid | Source and embedded manifests match: UserDefaults CA92.1 only, no collection, no tracking |
| PASS | No undeclared SDK data collection or required-reason APIs | No package/CocoaPods/Cartfile dependencies; source and Mach-O inventory contain only Apple frameworks. Network.framework is used only for configured-host validation; the app performs no page fetch or analytics request. |
| PASS | English localization is complete | 355 compiler-extracted catalog entries, 0 missing and 0 stale |
| PASS | Smallest and largest supported iPhone simulator layouts are usable | Earlier iPhone SE (3rd generation) and iPhone 16 Pro Max full UI suites passed 9/9 each, with current-source AX5 long-content 1/1 on both and independent Light/Dark/AXXXL/long-content visual acceptance. The new conditional link rows additionally pass 1/1 on SE3 at Large and 1/1 at Accessibility XXXL; these assertion-based runs do not constitute screenshot evidence. Physical-device acceptance remains separately BLOCKED. |
| PASS | VoiceOver critical journeys are usable | Independent source/tree and simulator audit passed labels, order, headings, countdown semantics, announcements, and recovery |
| PASS | Reduce Motion is respected | Independent audit confirms opacity-only character/weather changes and no press scaling when enabled |
| PASS | Contrast, non-color cues, touch targets, and text truncation pass | Independent light/dark/XXXL audit passed; measured accent 5.48:1 and Settings secondary text 5.22:1 |
| PASS | Notification-denied experience remains complete | Automated denied-permission onboarding completes without a system prompt |
| PASS | Empty, loading, failure, and recovery states are coherent | State views audited; empty/history and corrupt-settings recovery are automated, including explicit reset |
| PASS | Pet art and app icon are production-ready | Manifest, prompts, hashes, alpha/contact sheets, asset compilation, and 1024px opaque default/dark/tinted icons pass |
| PASS | Copy contains no death, punishment, shame, or manipulative pressure | Scoped source/catalog search returned no matches; rendered-copy audit passed |
| PASS | Core app functions without a network connection | Every core flow uses local SwiftData/UserDefaults/notifications. The conditional privacy/support links are nonessential to core operation, appear only after valid Release configuration, and are absent from the current empty-key archive. The privacy-policy link is nevertheless mandatory for release. |
| NOT RUN | Install, upgrade within 1.0 builds, and delete/reinstall behavior are understood | Atomic delete/reset are tested, but a signed-device upgrade and reinstall matrix has not run |

## C. Real-iPhone Gates

These require a supported physical iPhone. Simulator evidence cannot replace them.

| Status | Requirement | Evidence required |
| --- | --- | --- |
| BLOCKED | Signed development build installs and launches on iOS 18+ | Device model/OS, signing identity, install log, and launch evidence |
| BLOCKED | Timers survive backgrounding, termination, lock, and relaunch | Timestamped device matrix with expected/actual deadlines |
| BLOCKED | Local notifications arrive at the expected time | Timestamped foreground/background/locked-device evidence |
| BLOCKED | Notification taps and actions route to the correct pet and cycle | Screen recording or exact device steps |
| BLOCKED | Multiple pets can run independently | Device evidence with simultaneous active cycles |
| BLOCKED | Sound and haptic settings match behavior | Device evidence with silent mode and app toggles |
| BLOCKED | Dynamic Type, VoiceOver, and Reduce Motion pass on device | Accessibility checklist and recordings |
| BLOCKED | Battery, memory, launch, animation, and scrolling are acceptable | Instruments/Organizer evidence proportional to app scope |

Blocked reason until resolved: a physical supported iPhone, valid signing identity, and provisioning profile must be available to the operator.

## D. Archive and Distribution Gates

| Status | Requirement | Evidence required |
| --- | --- | --- |
| PASS | Local toolchain meets Apple's current upload SDK floor | Xcode 26.6 (17F113) builds with `iphoneos26.5`; Apple requires Xcode 26+ and iOS 26 SDK+ for uploads beginning 2026-04-28. The iOS 18.0 deployment target remains valid. This does not prove upload acceptance. |
| PASS | Unsigned archive structure is internally consistent | `/private/tmp/LaundryPets-ReleaseCheckpoint-Final-Unsigned-20260811.xcarchive`: arm64; correct bundle/version/build, device family, portrait orientation, iOS 18.0 minimum, full-screen/export key; compiled assets/icons; embedded privacy manifest SHA-256 `6452295a6ad29254c92c668038f2c6a2cfd440c07cda81f814e996ac215b8415`; Apple frameworks including Network.framework; matching binary/dSYM UUID `079B725C-8E8F-3C6D-B079-FD92AB104B6B`; live delivered-notification cleanup symbols/selectors present; Release excludes the `DEBUG` compilation condition and guarded test seams; empty custom privacy/support URL keys; no fixture, test flag, configured domain, test bundle, or newer production source. This is local packaging evidence only. |
| BLOCKED | Bundle ID and required capabilities exist in the Apple Developer account | Developer portal record and entitlements comparison |
| BLOCKED | Distribution certificate/profile or managed signing is valid | Successful signed archive/upload validation |
| BLOCKED | Release archive is created from the candidate commit | Candidate must first be frozen; signed archive requires the release owner’s signing access and approval |
| BLOCKED | Signed archive contains only intended architectures/resources/entitlements | Local unsigned packaging can prove structure, but signing identity, profile, final entitlements, and Organizer validation require the signed candidate archive |
| BLOCKED | Organizer validation passes | Requires the signed archive and Apple credentials |
| BLOCKED | Signed archive symbols are present and retained | Local unsigned binary/dSYM checks do not replace the retained dSYM from the signed candidate archive |
| BLOCKED | App Store Connect app record exists with correct bundle ID/SKU | App record URL or identifier |
| BLOCKED | Build number is unused, upload succeeds, and the build finishes processing | App Store Connect delivery log and processed build record; upload success alone is not processing success |
| BLOCKED | Uploaded build has no unresolved Missing Compliance or validation state | Processed App Store Connect build status plus export-compliance resolution when requested |
| BLOCKED | Upload distribution mode preserves intended release path | Choose **TestFlight & App Store** for a build intended for external TestFlight or customers. **TestFlight Internal Only** builds can be added only to internal groups and cannot be submitted for external testing or to customers. |
| BLOCKED | TestFlight internal testing is approved by the release owner | Explicit approval plus selected group of eligible App Store Connect users (Apple permits up to 100 internal testers) |
| BLOCKED | TestFlight smoke test passes on a clean install | Tester/device/version evidence |
| BLOCKED | External TestFlight information and beta review pass, if external testing is used | Beta description, feedback email, review contact/notes, eligible non-internal-only build, TestFlight App Review status, and tester evidence. Apple permits up to 10,000 external testers; the first external build requires full review, while later builds may not. |
| BLOCKED | TestFlight expiry is tracked | Record upload date and 90-day availability deadline; expired or manually expired builds are unavailable to testers |
| BLOCKED | Customer-distribution build is selected for version 1.0 | Normal processed build attached to the version; an Internal Only build is ineligible |

No signed upload, TestFlight distribution, or App Review submission may occur without the release owner’s explicit approval.

Current primary references: Apple’s [SDK minimum requirement](https://developer.apple.com/news/upcoming-requirements/), [Xcode distribution flow](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases), [upload and processing flow](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/), [Internal Only restriction](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers), and [TestFlight review/90-day lifecycle](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview).

## E. App Store Content and Compliance Gates

| Status | Requirement | Evidence required |
| --- | --- | --- |
| BLOCKED | Public support URL is live with actual current contact information | HTTPS URL tested on desktop and mobile; no placeholder contact or generic landing page. The current Release support key is empty. |
| BLOCKED | Public privacy-policy URL is live and matches the binary | HTTPS URL plus final policy review. The current Release policy key is empty. |
| BLOCKED | The app links to that policy in an easily accessible place | The secure conditional seam is implemented and tested, but ReleaseCheckpoint Final intentionally has an empty policy key and renders no link. PASS requires the live owner URL, Release configuration, matching App Store metadata, physical-device opening, and a new signed frozen candidate. |
| BLOCKED | Optional in-app support link is configured and current | The secure conditional seam is implemented and tested, but ReleaseCheckpoint Final intentionally has an empty support key and renders no link. Configure only the published support page containing actual current contact information, then verify it on device. |
| NOT RUN | Metadata matches the exact release | Feature claims match the tested working tree, but the eventual URL-configured signed archive will differ from ReleaseCheckpoint Final. Reverify against that frozen archive and complete the separately blocked SKU/legal/contact/URL fields. |
| NOT RUN | Required iPhone screenshots are complete and accurate | Apple format/count/6.9-inch dimensions must pass. The project additionally requires capture from a Release build matching the frozen signed candidate; that exact-candidate rule is project policy, not an Apple screenshot-format requirement. |
| NOT RUN | App icon is final and passes archive validation | Local catalog/icon checks pass; archive and upload validation have not run |
| BLOCKED | Privacy nutrition label matches code and manifest | Candidate answers match local evidence, but owner attestation and App Store Connect entry are required |
| BLOCKED | Current age-rating questionnaire and category choice are complete | Answer the questionnaire required since 2026-01-31 from the binary, including content frequency, controls, capabilities, health/wellness, contests, and loot boxes. Candidate expectation is 4+ and **Not Applicable**, not Made for Kids; owner must confirm. Made for Kids is not inferred from family-friendly content and becomes binding after approval. |
| BLOCKED | Export compliance declaration matches the binary and storefronts | `ITSAppUsesNonExemptEncryption=NO` declares no encryption or only exempt encryption, including linked libraries, but it is not legal proof. Confirm the exact signed archive contains the correct key and resolve any processed-build **Missing Compliance** state or requested documentation; a separate questionnaire may be bypassed when the declaration is sufficient. |
| BLOCKED | Content rights are confirmed | Technical provenance, prompts, processing, hashes, system-asset usage, and dependency inventory are complete. The owner must answer whether the app contains, shows, or accesses third-party content and confirm distribution rights for the app, icons, generated/third-party assets, screenshots, previews, overlays, fonts, and metadata in every storefront. |
| BLOCKED | App Review contact and notes are accurate | Review path is tested; first/last name, phone, and email are still required from the owner |
| BLOCKED | Final external submission is approved | Explicit release-owner approval |

Current primary references: [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/), [App Review preparation](https://developer.apple.com/app-store/review/), [age-rating workflow](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating), [export compliance](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance), and [screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/).

## F. Final Requirement-to-Evidence Audit

Before declaring release readiness:

1. Freeze a candidate commit and unused version/build, then re-run every applicable local gate on that exact commit.
2. Verify each PASS is direct evidence of the same scope as its requirement; replace every **NOT RUN**, **FAIL**, and **BLOCKED** row or explicitly stop the release.
3. Reconcile PRODUCT.md, rendered behavior, APP_STORE_METADATA.md, privacy answers, screenshots, and archive inputs.
4. With explicit owner approval, create/reconcile the App Store Connect record and owner-supplied SKU, legal, contact, URL, rating, rights, and privacy fields.
5. Create the signed distribution archive from the frozen commit, retain its dSYM, inspect it, and pass Xcode **Validate App**.
6. Upload with **TestFlight & App Store** unless the release owner deliberately wants an internal-only build that can never move to external testing or customer distribution.
7. Wait for Apple processing; independently record delivery, warnings, processing status, and export-compliance state. None implies the others.
8. With explicit owner approval, complete internal TestFlight clean-device acceptance and any optional external beta review. Record the upload-based 90-day expiry date.
9. Select the eligible processed/tested build for version 1.0, complete all metadata, and obtain explicit owner approval before the separate App Review submission.
10. Record App Review and App Store release status separately; neither upload, processing, TestFlight, nor review submission proves customer availability.

Release readiness is proven only when every applicable row is PASS or justified N/A and no candidate change invalidates the evidence.
