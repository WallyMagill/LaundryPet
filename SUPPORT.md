# Laundry Pets Support

**Last updated:** August 11, 2026

**Applies to:** Laundry Pets 1.0 on iPhone with iOS 18 or later

> Publication note: This is the repository source copy for a future public support page. It is not a live support URL. Before publication, replace the contact placeholder below, publish the page at a public HTTPS URL, verify it on mobile, and remove this note.

Laundry Pets is a local-first laundry companion. It does not require an account, subscription, or network connection. Your companions, routines, active cycles, and history are stored on your iPhone.

## Timers

Laundry Pets saves an absolute deadline for every timed laundry step. The timer does not depend on the app remaining open. When you return to the app after backgrounding, locking, or relaunching your iPhone, Laundry Pets compares the saved deadline with the current time and restores the appropriate step.

If a timer does not look current:

1. Return to Laundry Pets and wait a moment for the active cycle to refresh.
2. Confirm that **Date & Time** is set correctly in iPhone Settings.
3. If the app cannot open your saved data, use **Try Again** on the recovery screen. Use **Reset Saved Settings** only when that option appears; it resets unreadable preferences while preserving laundry records.

Notifications are helpful reminders, but they are not the source of truth for a timer. You can finish every laundry flow without granting notification permission.

## Notification help

Laundry Pets can schedule two kinds of local reminders:

- **Timer-ready reminders** identify the companion and the next laundry action when a timed step is ready.
- **Laundry-due reminders** gently prompt you when a companion's recurring laundry is due.

To manage reminders inside Laundry Pets, open **Settings** and review **Notifications**, **Timer-ready reminders**, **Laundry-due reminders**, and **Notification sounds**.

If notification permission was denied:

1. Open the **Settings** tab in Laundry Pets.
2. Tap **Open iPhone Settings**.
3. Open **Notifications** and allow the notification options you want.

Delivery timing and presentation can also be affected by iPhone settings such as Focus and Scheduled Summary. If reminders remain unavailable, timers will still reconcile when you return to Laundry Pets.

## Reset settings without deleting laundry

Open **Settings** and tap **Reset Settings** to return notification, sound, haptic, reminder, and appearance preferences to their defaults. This keeps your companions and laundry history.

Resetting settings does not change the notification permission controlled by iOS. Use iPhone Settings to change that permission.

## Delete your laundry data

To permanently remove the laundry records stored by Laundry Pets:

1. Open the **Settings** tab.
2. Scroll to **Data**.
3. Tap **Delete All Laundry Data**.
4. Confirm **Delete Everything**.

This removes every companion, routine, active or past cycle, cycle event, history entry, and streak record from Laundry Pets on this iPhone. It also cancels pending Laundry Pets reminders and removes every delivered app-owned Laundry Pets notification from Notification Center.

This action cannot be undone because Laundry Pets 1.0 has no account, cloud sync, or server backup. It does not reset your app preferences or revoke the system notification permission. You can change notification permission in iPhone Settings.

For a smaller change, you can delete one companion from its edit screen or from **Settings > Companions**. Deleting a companion also removes its associated routine, cycles, and history, cancels its pending reminders, and removes delivered app-owned notifications whose decoded Laundry Pets payload identifies that companion.

## Privacy

Laundry Pets 1.0 has no advertising, analytics, tracking, account system, or required network connection. Read the repository source copy of the [Laundry Pets Privacy Policy](PRIVACY_POLICY.md) for a precise description of local storage, notifications, and deletion.

## Contact support

Contact: **[REQUIRED BEFORE PUBLICATION: owner-provided support email address or public support form URL]**

For a useful report, include:

- your iPhone model and iOS version;
- the Laundry Pets version and build shown under **Settings > About Laundry Pets**;
- what you expected, what happened, and the steps that led to it; and
- whether notification permission is allowed, denied, or not yet requested, if the problem involves reminders.

Do not include companion names, people's names, or other personal information that is not needed to understand the issue.
