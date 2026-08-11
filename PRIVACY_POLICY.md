# Laundry Pets Privacy Policy

**Last updated:** August 11, 2026

**Applies to:** Laundry Pets 1.0

> Publication note: This is the repository source copy for a future public privacy page, not a published policy or legal advice. Before publication, verify it against the exact release archive and App Store privacy answers, replace the owner-contact placeholder, publish it at a public HTTPS URL, and remove this note.

Laundry Pets is designed to work without an account or a required network connection. The app stores its first-release data locally on your iPhone and does not send your laundry data to the Laundry Pets release owner or to an analytics, advertising, or tracking service.

## Information handled by the app

Laundry Pets stores the information needed to provide its features:

- **Companion information:** the companion name you choose, the laundry category or person label it represents, and the selected character.
- **Routine information:** cadence, routine name, laundry steps, timer lengths, and related dates.
- **Cycle and history information:** active-cycle state, saved timer deadlines, completed or canceled cycles, cycle events, completion dates, and streak or progress totals.
- **Preferences:** onboarding completion, reminder choices, notification sounds, haptic feedback, and appearance.
- **Local notification content:** the companion name, relevant laundry action, local identifiers, and timing needed for an optional reminder and its actions.

Names and custom labels are supplied by you. Laundry Pets does not read your contacts or other apps to fill them in.

## How the information is used

The app uses this information only to:

- show your companions and their care state;
- run and restore laundry routines and timers;
- calculate recurring due dates, history, and streaks;
- apply your local preferences; and
- schedule and route optional local notifications to the correct companion and cycle.

## Storage and transmission

Companions, routines, cycles, and history are stored in the app's local SwiftData store. Preferences are stored in iOS UserDefaults. Laundry Pets 1.0 does not implement an account, CloudKit or other cloud synchronization, a developer-operated server, analytics, advertising, or third-party telemetry.

The app does not require a network connection for its core features and does not transmit the information listed above to the Laundry Pets release owner. Local notification requests are scheduled through Apple's UserNotifications framework and handled by iOS on your device; Laundry Pets does not send their contents to its own server.

Depending on your iPhone and Apple-account settings, Apple may include app data in device backups or otherwise process operating-system data under Apple's own terms. Laundry Pets does not control those Apple services and does not provide a separate server backup.

## Permissions

Laundry Pets may ask for permission to show alerts, badges, and sounds. Notification permission is optional. If you decline it, the app remains usable and timers reconcile when you return.

You can adjust Laundry Pets reminder and sound preferences inside the app. You can change the underlying notification permission at any time in iPhone Settings. Laundry Pets 1.0 does not request access to contacts, photos, camera, microphone, location, health data, calendars, or Bluetooth.

## Collection, tracking, and sharing

Laundry Pets 1.0:

- does not collect app data on a developer-operated server;
- does not use analytics or crash-reporting SDKs;
- does not use advertising or behavioral profiling;
- does not track you across apps or websites;
- does not sell personal information; and
- does not share in-app laundry data with third parties.

The release build must be rechecked before publication. If a network service, third-party SDK, account, cloud sync, analytics, crash reporting, or advertising capability is added, this policy and the App Store privacy disclosures must be updated before that version is released.

## Retention and deletion

Laundry data remains in the app's local store until you delete a companion, use **Delete All Laundry Data**, or the app's local container is removed by iOS. Restoring an iPhone from a device backup may restore data that was present in that backup.

To delete all laundry records from within the app:

1. Open **Settings**.
2. Under **Data**, tap **Delete All Laundry Data**.
3. Confirm **Delete Everything**.

This permanently removes companions, routines, active and past cycles, cycle events, history, and streak data from Laundry Pets on that iPhone. The app also cancels pending Laundry Pets reminders and removes every delivered app-owned Laundry Pets notification from Notification Center.

Deleting one companion removes that companion's records and pending reminders. The app also removes delivered app-owned notifications whose decoded Laundry Pets payload identifies that companion.

**Delete All Laundry Data does not remove app preferences or change the notification permission managed by iOS.** Use **Reset Settings** to return app preferences to their defaults, and use iPhone Settings to change system permission.

Laundry Pets 1.0 has no account or developer-operated server, so there is no separate remote account or server record to delete.

## Support communications

Laundry Pets has no in-app support upload. If you voluntarily contact support outside the app, the support channel will receive the contact details, message, and attachments you choose to provide. That communication is not automatically linked to your in-app laundry data because the app does not send an account or device identifier to support.

Avoid sending companion names, people's names, or other personal information unless it is necessary to resolve your request.

## Contact

Privacy questions and requests: **[REQUIRED BEFORE PUBLICATION: owner-provided privacy contact email address or public contact form URL]**

For product troubleshooting and deletion instructions, see [Laundry Pets Support](SUPPORT.md).
