# Compatibility and verification

## Target and evidence

The target is iPhone XS Max, A12, iOS 17.5.1 (21F90), Dopamine rootless and Sileo. The package declares iOS 17.x. Other devices and firmware combinations have no compatibility test results. The official Dopamine support table includes A12 on the target version. The release build uses the macOS Apple linker for the iOS 14+ arm64e ABI required by SpringBoard. The app can collect while open without enabling the background observer.

| Capability | Implementation and limits |
| --- | --- |
| Level and charge state | UIDevice battery monitoring. Optional IOKit connection flags distinguish a paused charger when present. |
| Optional gauge fields | Read-only AppleSmartBattery registry properties. Temperature is hundredths of a degree Celsius. Validated millivolts and signed milliamps produce net terminal watts. Positive current represents charge into the battery. Adapter input power and whole-device instantaneous power are separate quantities and unavailable here. |
| Health and ETA | Full-charge capacity divided by design capacity gives an estimate. The battery-service diagnosis is unavailable. ETA requires a continuous same-state window, at least three samples, five minutes and two percentage points of directional movement. Long gaps invalidate a trend. |
| Charging protection | All limits are reminders. No charge-control register writes or hardware overrides. Apple documents the configurable native charge limit for iPhone 15 and later. iOS retains control of the charger and its thermal protections. |
| Thermal response | Four native process thermal states. User-selected Celsius thresholds are advisory and are not certified safety cutoffs. A temperature rule that changes settings requires native thermal corroboration. High/critical mitigation and device-control permissions are opt-in. |
| Background observation | Normal iOS and Darwin notifications with adaptive sampling. Lock and frontmost application selectors are checked at runtime. Missing lock information suppresses app observations. Wi-Fi means an active en0 interface with an IP address. |
| Per-app analytics | Records elapsed time between matching, unlocked observations of selected bundle IDs. Short app switches between samples can be missed. No reliable background-duration, CPU, network, energy consumption, or unexpected background-energy alert for other processes is claimed. No other app's services, animations or processes are suppressed. |
| Profiles and alerts | Brightness and Low Power Mode require independent consent. Signature checks guard private selectors. Local alert delivery requires iOS permission. Refusal is logged. Profiles can reduce BatteryGuardian's own activity. Performance restores managed settings as applicable. Only the bundled warning sound and system sound are selectable. |
| Status bar and Control Center | Status badge is opt-in and hides if lock state or free space is unknown. CCSupport is optional. Actual host geometry, alert delivery, iOS routing and CC registration need device testing. |
| Storage and overhead | SQLite WAL, bounded logs, daily pruning, streamed export. The app reports sensor-worker CPU and wall time. Host benchmarks do not measure phone energy, total SpringBoard cost, or prove a net energy saving. |

## Automated checks

The CI job runs the production C policy checks, SQLite tests, Objective-C automation/configuration/storage tests on macOS, Clang static analysis, Theos compilation and package validation. It inspects actual Mach-O slices and signatures, tests the real maintainer scripts with isolated command recorders, stages the shared flat APT source and checks all referenced payload hashes. Exact results are available in [Actions](https://github.com/Rshad97/BatteryGuardian-Rootless/actions/workflows/build.yml).

## Physical-device test status

**No physical iPhone was connected for this release.** These acceptance checks remain open.

1. Install from Sileo, restart SpringBoard and verify Home Screen registration, native Settings, Arabic layout and a first timestamped sample.
2. Compare reported fields before and after attaching the charger. Confirm missing fields, a paused charger and genuine full charge are distinguishable. Observe normal operation without intentionally heating the battery.
3. Grant notifications and test a reminder with the app open and with the device locked. Try denial, cooldown, overnight scheduling and unplug restoration.
4. Opt in to each system change. Adjust brightness manually, change profiles, disable monitoring and uninstall. Verify baseline restoration, calls, alarms and notifications.
5. Test Safe Mode, respring recovery, badge layout, CCSupport, and coexistence with the user's existing tweaks. Compare idle and active battery consumption over matched sessions with the observer enabled and disabled.

## Research and licensing

Implementation is independent. No battery-management source or assets were copied from Battman (Torrekie non-commercial attribution license) or UIDeviceListener (GPL-3.0). The latter documents the limitations of its older monitoring route. Runtime headers for iOS 17.0.3 were used to cross-check method signatures. Runtime validation on 17.5.1 remains necessary.

- [Dopamine supported environments](https://github.com/opa334/Dopamine)
- [Apple charge limits](https://support.apple.com/en-us/108055)
- [Apple energy notifications](https://developer.apple.com/documentation/xcode/responding-to-power-notifications)
- [Theos rootless architecture](https://theos.dev/docs/rootless)
- [iOS 17 runtime declarations](https://github.com/MTACS/iOS-17-Runtime-Headers)
- [Battman](https://github.com/Torrekie/Battman) and [UIDeviceListener](https://github.com/eldade/UIDeviceListener)
