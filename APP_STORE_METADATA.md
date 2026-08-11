# Laundry Pets — App Store Metadata

This file is the English (U.S.) metadata source of truth for the first release. It is candidate submission copy, not evidence that every described feature has passed release verification. Reconcile it against the release build and [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) before entering it in App Store Connect.

## App Identity

| Field | Candidate value | Submission note |
| --- | --- | --- |
| App name | Laundry Pets | Locked product name |
| Bundle ID | dev.waltermagill.LaundryPets | Preserve |
| SKU | laundry-pets-ios-1 | Use unless App Store Connect reports it unavailable; cannot be changed after app creation |
| Primary language | English (U.S.) | Initial release language |
| Primary category | Lifestyle | Confirm in App Store Connect |
| Secondary category | Utilities | Approved release choice; confirm in App Store Connect |
| Copyright | [REQUIRED: year and legal rights-holder name] | Do not infer the legal entity |
| Version | 1.0 | Matches MARKETING_VERSION |
| Build | 1 | Confirm this build number is unused before upload |

Current Apple field limits were checked on 2026-08-11: the app name and subtitle are each limited to 30 characters, promotional text to 170 characters, the description to 4,000 characters, keywords to 100 bytes, and App Review notes to 4,000 bytes. Recheck [App information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/) and [platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information) immediately before submission.

Current candidate counts pass those limits: app name 12 characters, subtitle 24 characters, promotional text 144 characters, description 1,112 characters, and keywords 75 bytes.

## App Store Listing

### Subtitle

> Laundry care, with heart

### Promotional Text

> Turn towels, sheets, and everyday clothes into companions. Follow every wash, dry, and put-away step with gentle reminders and a little delight.

### Keywords

> laundry,timer,chores,habit,reminder,clothes,towels,sheets,home,productivity

### Description

Laundry Pets turns recurring laundry into a small act of care.

Create a companion for towels, sheets, everyday clothes, or someone whose laundry you manage. Choose a routine that fits the load, start the washer, and Laundry Pets keeps the next step clear from wash through dry or hang dry to put away.

Timers are based on saved deadlines, so you can leave the app and come back without losing your place. Optional local notifications remind you when a stage is ready. Each finished cycle restores your pet, adds to your history, and helps build a gentle laundry rhythm.

Why Laundry Pets:

- One companion is a complete experience
- Multiple pets for different categories or people
- Wash, dry, hang-dry, and put-away routines
- Customizable steps and timer lengths
- Simultaneous cycles for different pets
- Local history and encouraging streaks
- No account, ads, subscription, or analytics
- Your data stays on your iPhone

Laundry Pets is designed to support a habit, not judge it. There are no deaths, punishments, or guilt-driven messages—just a warm companion, a reliable timer, and one clear next step.

### What’s New in Version 1.0

Not applicable. App Store Connect does not provide the What’s New field for an app’s first version. Draft this field only for version 1.0.1 or later.

Before submission, verify every statement above against the exact archive. Remove or revise any feature that is not present and accepted in the release build.

## URLs

All submitted URLs must use HTTPS, be publicly reachable without authentication, work on mobile, and identify Laundry Pets.

| Field | Required value |
| --- | --- |
| Support URL | [REQUIRED: public Laundry Pets support URL] |
| Privacy Policy URL | [REQUIRED: public Laundry Pets privacy policy URL] |
| Marketing URL | [OPTIONAL: public Laundry Pets product URL] |

The support page must provide actual, current contact information—not a placeholder or a generic landing page. It should also include notification/timer troubleshooting, the current supported iOS version, and instructions for deleting local app data. The privacy page must match the shipped code and App Store privacy answers and cover what data is handled, every use, third-party access/protection, retention/deletion, and how consent can be withdrawn or data deleted. For this local-only app, state clearly when no remote record exists.

Repository source copy is prepared in [SUPPORT.md](SUPPORT.md) and [PRIVACY_POLICY.md](PRIVACY_POLICY.md). These local files do not satisfy the public-URL gates until the release owner supplies contact details, publishes them at the submitted HTTPS URLs, and verifies the hosted pages.

Apple requires both a privacy-policy URL in App Store Connect and an easily accessible privacy-policy link inside the app. These are separate gates under [App Review Guideline 5.1.1(i)](https://developer.apple.com/app-store/review/guidelines/#privacy).

The conditional external-link seam is implemented and tested:

| Release build setting | Generated Info.plist key | Conditional destination |
| --- | --- | --- |
| `LAUNDRY_PETS_PRIVACY_POLICY_URL` | `LaundryPetsPrivacyPolicyURL` | Settings → Privacy → View full privacy policy |
| `LAUNDRY_PETS_SUPPORT_URL` | `LaundryPetsSupportURL` | Settings → Help & Support |

Only validated HTTPS URLs with a valid DNS name or IP literal and valid optional port are accepted. User information, passwords, malformed hosts, invalid IP literals, and invalid ports are rejected; blank/invalid values render no link. Unit tests verify exact URL parsing and configuration mapping. UI tests verify conditional presence or absence, labels, accessibility semantics, and reachability without activating either link or launching a browser.

The PrivacyFinal Release archive intentionally contains both custom Info.plist keys as empty strings, so neither conditional link appears in that binary. Therefore the public privacy URL, current-contact support page, in-app privacy link, and support-link configuration gates remain **BLOCKED**. Eventual PASS requires the owner to publish and verify both live HTTPS pages, supply the final URLs, configure the Release build, enter the same privacy/support destinations in App Store Connect, test opening them on a physical device, and produce a new frozen signed candidate. The implemented seam, repository pages, or an App Store screenshot cannot substitute for those steps.

## App Privacy Candidate Answers

These answers reflect the locked local-only product direction and current privacy manifest. They still require an owner attestation against the exact archived binary and every embedded SDK.

- Data used to track users: **No**
- Data linked to the user: **None**
- Data not linked to the user: **None**
- Tracking: **No**
- Accounts: **None**
- Advertising: **None**
- Analytics or third-party telemetry: **None**
- Required-reason API declaration: UserDefaults, reason CA92.1

Apple currently directs a no-collection app to select “No, we do not collect data from this app,” while still requiring an iOS privacy-policy URL. The final answers must include the practices of every embedded partner. See [Manage app privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/) and Apple’s [UserDefaults required-reason reference](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype).

The binary now links Apple’s Network framework solely to validate configured URL hosts before showing the conditional external-link rows. Selecting a configured link hands its HTTPS destination to the system browser; Laundry Pets does not fetch the page, attach app data, or require either link for core functionality. The current Release archive has no configured domain. Re-audit the eventual live pages and support channel as separate external data practices.

If any app-operated network service, non-Apple SDK, analytics, crash reporting, account, cloud sync, or advertising capability is added, stop and redo the privacy manifest, privacy policy, nutrition label, and review notes before upload.

## Age Rating Candidate

Expected global result: **4+**, subject to App Store Connect's current questionnaire and any region-specific result. The product is intended to contain no objectionable content, unrestricted web access, user-generated content, gambling, purchases, or social features.

Complete the questionnaire that became mandatory for updates/submissions on January 31, 2026, including its content descriptors, in-app controls, capabilities, health/wellness topics, contests, loot boxes, and frequency questions; do not copy answers from an older questionnaire. The expected result is not a substitute for the calculated rating. The current release assumption is **Not Applicable** under Age Categories and Override, not **Made for Kids**. A broadly family-friendly app is not automatically a Kids-category app. Selecting Made for Kids is an owner decision for an app specifically intended for children, and after approval Apple says that selection cannot be changed and all subsequent updates must follow the Kids category rules. Recheck [Set an app age rating](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating) before submission.

## App Review Information

### Contact

- First name: [REQUIRED]
- Last name: [REQUIRED]
- Phone: [REQUIRED]
- Email: [REQUIRED]

### Sign-in Information

No sign-in is required. Laundry Pets has no account system.

### Candidate Review Notes

> Laundry Pets is an iPhone-only, portrait-only, local app. It does not require an account, purchase, subscription, or network connection. Local notifications are optional; all core screens remain available if permission is declined.
>
> To review the core flow:
> 1. Launch the app and create a laundry pet.
> 2. Choose a preset routine or create a custom routine.
> 3. Start a laundry cycle and follow the current-stage action.
> 4. Open History after completing the final put-away step.
>
> Pet, routine, timer, settings, and history data remain on the device. The app does not include analytics or third-party SDKs. When configured for release, the Privacy and Help & Support rows open the published HTTPS pages in the system browser; those external pages are not required for the laundry workflow.

Update the numbered path to match the exact release UI. If a reviewer cannot reach completion without waiting for a real-world timer, document the actual review-safe path provided by the release build; do not mention hidden debug controls that are absent from the submitted archive.

## Screenshots and Promotional Assets

Use [APP_STORE_SCREENSHOT_PLAN.md](APP_STORE_SCREENSHOT_PLAN.md) for the frozen-build shot order, reproducible state recipes, device strategy, claim boundaries, and capture gate.

Apple's submission-level requirements and this project's capture policy are intentionally distinct. Apple requires accurate screenshots that show the app in use and conform to the accepted count, format, and dimensions; it permits explanatory overlays and does not universally prohibit status bars or device-frame treatments. Laundry Pets additionally requires its final screenshots to be recreated from the frozen Release candidate associated with the signed archive and uses a native-status-bar, no-device-frame visual system. Those are project evidence/design policies, not claims that Apple mandates capture from the archived binary or bans every marketing treatment.

Required before submission:

- Between one and ten App Store screenshots captured from the exact release candidate at an accepted current iPhone size
- No debug content, placeholder copy, clipped text, or simulated notification permission state
- Screenshot ordering that communicates companion creation, the one-pet home, an active cycle, completion, and history
- Final 1024 × 1024 opaque app icon with no transparency
- All generated art checked for consistency, rights, accidental marks, and legibility at final sizes
- Optional app preview only if it materially improves the listing and meets current App Store specifications

Screenshots may be JPEG, JPG, or PNG and cannot contain an alpha channel. Apple currently accepts `1260 × 2736`, `1290 × 2796`, and `1320 × 2868` portrait images for the 6.9-inch iPhone set. One 6.9-inch set is sufficient for this iPhone-only app when the interface is the same across sizes; App Store Connect scales it for smaller devices, while a 6.5-inch set is required only when a 6.9-inch set is not supplied. Recheck Apple’s [current screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/) before capture. As a Laundry Pets design rule, keep the native status bar and omit device frames, ratings, pricing, badges, notification banners, and unsupported claims.

## Export Compliance and Content Rights

- The current generated Info.plist sets `ITSAppUsesNonExemptEncryption` to `NO`, declaring that the app uses no encryption or only exempt encryption, including through linked libraries. Apple uses this key to bypass repeated encryption questions when no export documentation is required; it is not itself legal proof that the owner’s classification is correct.
- The app currently uses Apple's CryptoKit only to create a SHA-256 digest of local notification state. Re-audit the exact signed binary and answer App Store Connect's encryption questions truthfully for the intended countries. If the uploaded build shows **Missing Compliance**, resolve the export-compliance questions or required documentation before TestFlight/App Store use. See Apple’s [export-compliance overview](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance).
- Source and binary audits found no downloaded/streamed content feed or externally branded media. App Store Connect's Content Rights field nevertheless requires an owner answer based on whether the app contains, shows, or accesses third-party content, including any bundled asset the owner determines falls within that scope.
- Separately confirm the right to distribute every character, icon, generated illustration, screenshot, app preview, editorial overlay, font, sound, symbol, copy/metadata element, and any future third-party content in every selected storefront. Technical provenance, hashes, and an absence of external feeds do not replace the owner’s legal attestation. Attach authorization in Review Notes when a third-party trademark or copyrighted work requires it.

## Build Toolchain Gate

Since April 28, 2026, Apple requires iOS uploads to be built with Xcode 26 or later and the iOS 26 SDK or later. The current local toolchain—Xcode 26.6 (17F113) with `iphoneos26.5`—meets that floor while retaining the app's iOS 18.0 deployment target. This local match does not prove signing, upload acceptance, or App Store processing. Recheck Apple’s [current SDK minimum requirements](https://developer.apple.com/news/upcoming-requirements/) and supported upload toolchain immediately before the final archive.

## Intended TestFlight and App Store Flow

No step below has been externally executed:

1. Freeze the candidate commit, choose an unused build number, and rerun the release gates.
2. With explicit owner approval, create/reconcile the App Store Connect app record using the final bundle ID and SKU.
3. Create a signed App Store distribution archive, retain its dSYM, and run Xcode **Validate App** as a preflight.
4. Choose **TestFlight & App Store**, not **TestFlight Internal Only**, if this build may be used for external TestFlight or customer distribution. Apple limits an Internal Only build to internal tester groups and it cannot be submitted for external testing or to customers.
5. Upload and wait for Apple processing to complete. A successful upload is not a processed/usable build; review warnings and resolve any validation, privacy-manifest, or **Missing Compliance** state before distribution.
6. With explicit owner approval, assign the processed build to an internal TestFlight group (up to 100 eligible App Store Connect users) and complete the clean-install smoke matrix.
7. If external testing is desired, supply the beta description, feedback email, review contact, and review notes, then submit the eligible build to TestFlight App Review. Apple permits up to 10,000 external testers; the first build added to an external group requires full review, while later builds may not.
8. Track the 90-day TestFlight availability window from upload. Expiration or manually expiring a build ends tester availability and may require a newer build.
9. Only after acceptance and explicit owner approval, select the eligible processed build for version 1.0, complete every metadata/compliance field, and separately submit it for App Review. TestFlight processing, beta approval, App Review submission, and App Store release are separate states.

See Apple’s [upload-build flow](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/), [internal-tester restriction](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers), and [TestFlight overview](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview).

## Submission Boundary

Creating the App Store Connect record, uploading a signed build, selecting a build, completing compliance questionnaires, distributing through TestFlight, or submitting for App Review are externally visible actions. They require credentials and the release owner’s explicit approval after the evidence checklist is complete. A local unsigned archive is useful packaging evidence, but it cannot satisfy any of those external gates.
