# Timely 1.3.2 interoperability patches

This project provides patches and a local build script to make Timely Alarm Clock 1.3.2 usable on modern Android, with a single build for Android 14 and 15. The project is distributed as patches and build tooling only. Supply your own copy of the original APK and build and sign the patched APK locally.

## What the patches change

- Raise the target SDK from 21 to 24 so the same APK can be sideloaded on Android 14 and 15.
- Start Timely in local mode without a Google account. The patch uses the app's existing database defaults, preserves existing records, and disables Google account sync.
- Add notification-based alarm and timer alerts on Android 10 and later. Timely creates the custom channels when it needs to post an alert and notifications are enabled. Countdown timers use idle-capable exact alarms on Android 6 and later. [Android full-screen intent behavior](https://source.android.com/docs/core/permissions/fsi-limits)
- Hide the “Add alarm” swipe hint while Settings, the alarm editor, or the time picker is open. When you return to the alarm list, the hint reappears if the tutorial is still active. Timely uses its original rules to record tutorial completion.

## Android compatibility

The APK declares **minimum SDK 15**, which corresponds to Android 4.0.3, and **target SDK 24**, which corresponds to Android 7.0 and controls which compatibility behaviors Android applies. The same APK meets the standard SDK requirements for sideloading across the versions below. [Android SDK manifest reference](https://developer.android.com/guide/topics/manifest/uses-sdk-element.html)

| Android version | Installation and testing |
| --- | --- |
| 4.0.3–13 | Meets the declared minimum SDK. These versions have not been retested. |
| 14–15 | Intended versions for this patch. Android 14 requires target SDK 23 and Android 15 requires 24 for fresh installs. [Android 14](https://developer.android.com/about/versions/14/behavior-changes-all#minimum-target-api-level) · [Android 15](https://developer.android.com/about/versions/15/behavior-changes-all#minimum-target-api-level) |
| 16–17 | Meets the target SDK requirement in AOSP. Timely's runtime behavior on these versions is unverified. [Android 16 source](https://android.googlesource.com/platform/frameworks/base/+/android16-release/services/core/java/com/android/server/pm/PackageManagerService.java) · [Android 17 source](https://android.googlesource.com/platform/frameworks/base/+/android17-release/services/core/java/com/android/server/pm/PackageManagerService.java) |

A reported crash on screen rotation is still unresolved.

## Screenshots

<p>
  <img src="img/alarm.jpg" width="170" alt="Timely alarm screen">
  <img src="img/clock.jpg" width="170" alt="Timely clock screen">
  <img src="img/timer.jpg" width="170" alt="Timely countdown timer">
  <img src="img/stopwatch.jpg" width="170" alt="Timely stopwatch">
</p>

## Build locally

On macOS or Linux, install Bash, Python 3, a JDK with `keytool`, Apktool 3.0.3, and Android SDK Build Tools. The build was tested on macOS with Build Tools 36.0.0. Keep `build.sh` and `patches/` together.

```sh
bash build.sh "/path/to/original-timely.apk" "./timely-patched.apk"
```

The patch applies to the original Timely 1.3.2 APK with the SHA-256 below. The filename can vary.

```text
40def80f41cf471d7e37242eeda97444285c0d2a76f57543ccb7eb044af91669
```

The script checks the input, applies the patches, and aligns, signs, and verifies the result. It finds `aapt`, `apksigner`, and `zipalign` on your `PATH` or in your Android SDK. Set `ANDROID_BUILD_TOOLS` to the Build Tools directory if needed. If you omit the output path, the script writes `dist/timely-1.3.2-android14.apk` locally.

Keep the generated `.signing/` directory private and back it up. Reuse it to sign future builds that can update your installation in place. Share the patch files and build script with other users so they can build with their own keys.

## Install and test

Open your locally built APK on the device, or run the following with USB debugging enabled.

```sh
adb install -r ./timely-patched.apk
```

Android requires matching signing keys for in-place updates. If you have the publisher-signed Timely installed, record any alarms you want to keep before uninstalling it. Uninstalling erases its local data.

On Android 13 and later, enable notifications under **Settings → Apps → Timely → Notifications** before testing. If the system permission prompt is unresponsive, use that settings screen or grant the permission with ADB and reopen Timely. [Android notification permissions](https://developer.android.com/develop/ui/compose/notifications/notification-permission#test-your-app)

```sh
adb shell pm grant ch.bitspin.timely android.permission.POST_NOTIFICATIONS
```

Build verification covers the target SDK, APK alignment, and signatures. Before relying on the app, test a countdown and a scheduled alarm with the phone locked. Check that the alarm rings, snooze and dismiss work, and a scheduled alarm still fires after reboot.
