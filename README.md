# WorkdayGuard

WorkdayGuard is a native macOS menu-bar app that tracks active work time and helps prevent overworking.

The current daily total stays visible in the menu bar:

`👩🏻‍💻 H:MM`

## Features

- Tracks time while the Mac is awake, unlocked, and actively used
- Pauses after a configurable period of inactivity
- Pauses when the screen locks, the user session becomes inactive, or the Mac sleeps
- Launches automatically at login
- Prevents multiple app instances from running
- Sends warnings before and when the daily work goal is reached
- Reserves manually entered meeting time against the daily work allowance
- Stores local daily history and displays the last seven days
- Synchronizes work history to the user's private iCloud database once per day

## Meeting allowances

Meeting time entered for the current day reduces the regular-work target.

For example:

- Daily goal: 8 hours
- Reserved meeting time: 1 hour
- Regular-work target: 7 hours

After seven hours of active work, WorkdayGuard tells you to stop regular work because the remaining hour is reserved for meetings.

Meeting allowances are date-specific and reset to zero on a new day.

## Requirements

- macOS 14 or later
- Xcode
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)
- An Apple Developer account with iCloud capability only if you need CloudKit synchronization

## Project setup

Install XcodeGen:

```shell
brew install xcodegen
```

Generate and open the Xcode project:

```shell
cd /path/to/WorkdayGuard
xcodegen generate
open WorkdayGuard.xcodeproj
```

### Local build without a paid Apple Developer account

Use the default **WorkdayGuard** scheme. Debug builds use `WorkdayGuard-Local.entitlements`, which omits iCloud/CloudKit capabilities so Xcode can sign the app with a free personal Apple ID.

In Xcode:

1. Select the **WorkdayGuard** scheme.
2. Select the WorkdayGuard target.
3. Open **Signing & Capabilities**.
4. Enable **Automatically manage signing** and choose your personal Apple ID team.
5. Build and run.

Local builds keep all tracking, reminders, and history on disk. iCloud sync is disabled.

### Full build with iCloud sync

Use the **WorkdayGuard-iCloud** scheme when you have a paid Apple Developer account.

In Xcode:

1. Select the WorkdayGuard target.
2. Open **Signing & Capabilities**.
3. Select your Apple Developer team.
4. Confirm that CloudKit uses the `iCloud.com.zaghajani.WorkdayGuard` container.
5. Build and run the app.

## iCloud synchronization

Local tracking continues to work without a network connection.

Automatic synchronization runs at the first opportunity each calendar day:

- At midnight when the app is running
- On the next launch when midnight was missed
- After 15 minutes when a sync attempt fails

Use **Settings → iCloud → Sync Now** to trigger a manual synchronization.

Before distributing the app, deploy the CloudKit development schema to production in CloudKit Console.

## Local storage

Work history and meeting allowances are stored under:

```text
~/Library/Application Support/WorkdayGuard/
```

Work history remains local when iCloud is unavailable and synchronizes when CloudKit becomes available again.

## Creating a DMG

Create a signed Release archive in Xcode and export `WorkdayGuard.app`. Then package it:

```shell
mkdir -p dmg-root
cp -R "/path/to/WorkdayGuard.app" dmg-root/
ln -s /Applications dmg-root/Applications
hdiutil create \
  -volname "WorkdayGuard" \
  -srcfolder dmg-root \
  -ov \
  -format UDZO \
  "WorkdayGuard.dmg"
rm -rf dmg-root
```

Distribution outside your own Mac requires appropriate signing and notarization.
