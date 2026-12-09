# M1 toolchain baseline

Issue [#1](https://github.com/4digit314/Ruffle/issues/1) is in progress. This is a minimal setup probe, not a pilot build or a working raffle application.

## Local setup observed on 9 December 2026

| Component | Observed version |
| --- | --- |
| Flutter | 3.50.2 stable, framework `7ba05ddf9b7af365a5d690bd7c42718d74a17a75` |
| Dart | 3.14.2 |
| JDK | Microsoft OpenJDK 21.0.8 |
| Android command-line tools | 15859902; downloaded archive SHA-256 `90ae805d20434428bffcb699c290860f19bb5f66a67e6b330067e3de801fb04a` |
| Android platform tools | 37.0.3, ADB 1.0.41 |
| Android platform/build tools | API 36 / 36.0.0, installed locally |

The SDKs and Gradle cache are local to the ignored `.project-setup` directory. The Android app uses provisional ID `com.example.ruffle` and a debug signing key for its release-mode feasibility build. Neither the ID nor signing key is suitable as the stable update-preserving pilot identity. Android minSdk is 29; the generated iOS project targets iOS 16. The iOS project has not been built or tested.

For a PowerShell session on this host, set `JAVA_HOME` to the JDK, `ANDROID_HOME` to the local Android SDK, and `GRADLE_USER_HOME` to a suitable local cache. Run Flutter from `.project-setup/flutter/bin/flutter.bat`: `flutter doctor -v`, `flutter pub get`, `flutter analyze`, and `flutter build apk --release`. Configure the corresponding paths for another machine; do not commit local SDKs, `local.properties`, signing keys, or device identifiers.

## Results on 9 December 2026

- `flutter analyze` passed; a clean release build succeeded. The APK SHA-256 was `f2c005c40e2b7007f2c8ccd1d39849c55adbb5a58ff6f63830e5b020e8f21169`. APK inspection reported minSdk 29, targetSdk 36 and the configured backup rule references.
- `flutter doctor -v` reported the Android toolchain ready. Flutter and Dart were not on the system PATH; the commands above use the local SDK explicitly. No system-wide PATH change was made.
- ADB identified the Samsung Galaxy Tab S10+ as model SM-X826B, Android 16 / API 36, One UI build property 80500, build `BP4A.251205.006.X826BXXSBDZI2`, security patch 2026-09-05. The display reports 1752 × 2800 pixels; active mode 2 was approximately 120 Hz during observation, with 30, 60 and 120 Hz modes reported. The device reported 11,489,048 kB total memory and 428 GiB available on `/data` at the time of testing.
- ADB installed the release APK successfully and launched `com.example.ruffle`; Android reported its activity as the resumed activity. No iOS build or device validation is implied.
- The user confirmed that a Mac with Xcode and a physical iPad are unavailable. Physical iPad feasibility under issue #4 remains pending.

## Pending evidence

- Verify the backup and device-transfer exclusions on the Samsung firmware in later storage/device testing. The baseline stores no application records.
