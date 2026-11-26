# Release verification · 1.0.0

The public package was compiled on the GitHub macOS runner from commit `ea1c8fb848320011a807f715475e57b9fd9aeb38`. The release and its separate SHA-256 checksum file are attached to [v1.0.0](https://github.com/Rshad97/BatteryGuardian-Rootless/releases/tag/v1.0.0). The [complete build and execution log](https://github.com/Rshad97/BatteryGuardian-Rootless/actions/runs/45808429120) records each check.

| Check | Observed result |
| --- | --- |
| Calculation, thresholds and sampling policy | 58 assertions passed, including unavailable readings, discharge sign, hysteresis, overnight windows, conflicting charge direction and collection gaps. |
| SQLite tests | Four tests passed, covering concurrent writers, database integrity, transaction rollback, schema reuse, retention and unknown readings. |
| Objective-C production code on macOS | Automation priorities, thermal mitigation, notification cooldown, configuration validation, concurrent preference updates, reopening the store, exports and cleanup passed. |
| Clang static analyzer | All iOS Objective-C translation units passed the configured analyzer checks. |
| Theos release build | All five executable components compiled. The three system-loaded components contain arm64 and the versioned arm64e slice. |
| Debian package inspection | Verified identifier, version, architecture, dependencies, deployment target, executable signatures, install paths, language files, icon, sound and SpringBoard filter. |
| Installation lifecycle simulation | Real postinst and prerm scripts exercised in an isolated root with recorders for the iOS-only helpers. Configure, upgrade, reconfigure and remove produced the expected calls. |
| Staged shared source | All five indexed package IDs, referenced payload SHA-256 digests, compressed indexes, Release metadata and depiction passed. |
| Release download | Downloaded the public GitHub asset and checked its size, SHA-256 and package structure against the build. |

The [Pages deployment](https://github.com/Rshad97/FreeFall-Rootless/actions/runs/45809026416) completed. An independent HTTP download from the live [Sileo source](https://rshad97.github.io/FreeFall-Rootless/) confirmed the release checksum, size, both compressed indexes, Release digests, icon and both depictions. The index contained BatteryGuardian and all four previously published package IDs.

**Release file:** `com.rashad.batteryguardian_1.0.0_iphoneos-arm64.deb` (201,638 bytes)

**SHA-256:** `7fb86510e541dd6d1005d3d9aa0811b783bbc8eabf4668bcd5e7ea86dc0aef3d`

The macOS benchmark took 2.73 ms of host CPU for one million executions of the interval-selection function. Phone energy impact, end-to-end installation on an XS Max, UI rendering, background notification delivery, hardware metrics, recovery after an actual SpringBoard crash and coexistence with other installed tweaks require [physical-device checks](Compatibility.md).
