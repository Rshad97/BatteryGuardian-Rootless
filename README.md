# BatteryGuardian – Rootless

<img src="Assets/Icon-1024.jpg" width="112" alt="BatteryGuardian app icon">

Battery monitoring, charging reminders and reversible power profiles for a jailbroken iPhone. Version **1.0.0** targets the iPhone XS Max (A12) running iOS 17.5.1 with Dopamine. The native application and Settings panel support English, Arabic, right-to-left layouts and system appearance.

## Install with Sileo

1. Add [Rashad Repo](https://rshad97.github.io/FreeFall-Rootless/) in Sileo and refresh its sources.
2. Install **BatteryGuardian – Rootless** and select **Restart SpringBoard**.
3. Open **BatteryGuardian**. The initial configuration collects readings while the application is visible. Choose **Manage → Alerts → Request notification permission** to receive alerts.
4. Enable **Manage → Settings → Background monitoring** for locked-screen and other-app observations. Grant brightness and Low Power Mode permissions individually under **Power profiles**. The charging limit is a reminder on XS Max.

The [release](https://github.com/Rshad97/BatteryGuardian-Rootless/releases/tag/v1.0.0) contains the Debian package and SHA-256 digest. Consult the [compatibility report](Docs/Compatibility.md) for device checks and unavailable readings.

## What the app measures

The dashboard reports iOS battery level and thermal state. A read-only battery gauge supplies optional voltage, current, temperature, design capacity, full-charge capacity and cycles. Signed watts describe the battery terminal. Capacity ratios and time forecasts are labeled as estimates. Gaps and unknown values remain visible in history and exports.

Five editable profiles combine a brightness cap, Low Power Mode preference and sampling interval. Automation supports battery, temperature, charger state, local time windows, selected app, Wi-Fi interface, lock and thermal state. Higher priority wins. Equal priorities use the rule identifier as a stable tiebreaker. Numeric rules have hysteresis. One-shot actions have cooldowns. When a condition ends, evaluation returns to the remaining matching rules and the configured default.

Charge reminders support 60, 70, 80, 85, 90, 95 and 100%, an overnight window, and a per-session override. The history tab contains interactive charts, observed session summaries and CSV/JSON export. A per-app ranking counts sampled foreground intervals for bundle IDs explicitly selected by the user. The optional status badge appears only when the observer finds space. The optional Control Center module needs CCSupport and manual selection.

## Build

Use macOS with Xcode command-line tools, Theos, ldid, dpkg and the patched iPhoneOS16.5 SDK. The deployment target is iOS 17.0. Applications and command-line helpers use arm64. System-loaded bundles also contain the versioned arm64e ABI. [.github/workflows/build.yml](.github/workflows/build.yml) pins Theos and checks the SDK digest.

```sh
python3 scripts/embed.py
make clean
make -j3 package FINALPACKAGE=1
python3 scripts/verify_package.py --release packages/*.deb
```

## Data and recovery

SQLite history is stored in the mobile user's private BatteryGuardian directory. Retention defaults to 90 days. Exported files leave the device only through the share sheet you select. Background collection uses the SpringBoard process and battery/thermal notifications. There is no additional always-running daemon. The removal helper drops privileges and waits for owned system settings to be restored. Preferences and history are retained on ordinary removal. Recovery in the app can disable monitoring, restore settings and clear suspension after a failure.

## Development and verification

See [the release test results](Docs/TestResults.md), [compatibility and device checks](Docs/Compatibility.md), [the test suite](Tests), [build runs](https://github.com/Rshad97/BatteryGuardian-Rootless/actions) and [the changelog](CHANGELOG.md).
