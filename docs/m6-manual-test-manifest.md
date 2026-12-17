# M6 Android manual-test artifact manifest

Prepared for #23 on 17 December 2026. **Preparation only: this is the existing
debug-signed release-mode manual-test artifact, not an accepted signed pilot.**
Signing/final identity, M13 OEM transfer, decoder-budget review and further
worst-case automated checks remain operator-deferred. This manifest does not
select a final identity or change the approved acceptance gates.

| Field | Verified value / evidence |
| --- | --- |
| Historical baseline runtime source | `0e2f771ae590af77ff5b9ad5ca48dc538063af09` |
| APK filename | `m6-wp22-bluetooth-fixed-release.apk` (local ignored artifact) |
| Size | 67,117,422 bytes |
| SHA-256 | `f5f62335a336934519d469fb4f03568bdd0d05136852994abb67c6b0d0ccd0e9` |
| Package | `com.example.ruffle` — provisional |
| Version | 0.1.0, code 1 |
| Signature | Existing debug identity; APK signature verification exits 0 |
| Certificate SHA-256 | `5a53d6e4d945cf10269465ae23fc95c6b81acdbb62120d7cb93f10e6ed39df27` (public fingerprint, not a key) |
| SDK | Minimum 29; target/compile 36 |
| ABI coverage in APK | arm64-v8a, armeabi-v7a, x86_64; device acceptance is arm64 Galaxy only |
| Recorded toolchain | Flutter 3.50.2 / Dart 3.14.2; Microsoft JDK 21.0.8; Android build tools 36.0.0; NDK 28.2.13676358 |
| Ordinary build recipe | `flutter build apk --release --no-pub`, default `lib/main.dart`, normal all-ABI build; no isolated probe flags |
| Dependencies | Committed dependency/Gradle locks at runtime source; use the [toolchain baseline](m1-toolchain-baseline.md) |
| Test device | Samsung Galaxy Tab S10+, Android 16 / API 36; firmware qualifications in [validation](m6-android-validation.md) |
| Acceptance references | [#21](https://github.com/4digit314/Ruffle/issues/21), [#22](https://github.com/4digit314/Ruffle/issues/22), [M6 validation](m6-android-validation.md) |
| Final pilot identity / key custody | Deferred; no final key created or selected |
| Final pilot APK / update pair / handover | Pending; this file does not fulfil final AC17 |

## Historical baseline verification performed for #23 preparation

Read-only reinspection of the preserved APK confirms size/checksum, package,
version, SDK/ABI metadata and valid signature. The connected Galaxy's installed
ordinary base APK SHA-256 matches the above artifact exactly. No app launch,
install, update, uninstall, data clear, key change or deferred test was performed
for this verification. Device identity and raw package paths remain local.
The source attribution and original build checks come from the committed
[M6 evidence](m6-android-validation.md#bluetooth-fix-release-validation-and-deployment);
this inspection is not a new source build or functional rehearsal.

The local artifact stays outside Git. Supply any eventual pilot APK through the
agreed private/local delivery path, alongside its own manifest and checksum.
Do not rename this candidate as an accepted pilot or rebuild current branch HEAD
and assume it reproduces this hash. A later source or signing change needs a new
manifest and applicable regression/install-update evidence.

## Current installed manual-test build

The operator-authorised PR #42 update is now installed from runtime source
`0caf3b8`: 0.1.0+1, 74,386,191 bytes, SHA-256
`a55573e60aa2da2d4192a28eb5722de2c6f9ad89ea8d47a31c2289c3899a6d31`.
The provisional package and debug certificate above are unchanged. Existing
events are visible and completed T3 results retain their acknowledged winner
order. See the [deployment record](m6-main-integration.md#galaxy-deployment-for-manual-testing)
for preservation checks. The [saved partial-result comparison](m6-main-integration.md#saved-partial-result-verification-after-update)
also passes: M01-M02 retains ticket 109 acknowledged, 1/3 draws and two prizes remaining. The table above
retains the original M6 acceptance baseline; it is no longer the installed APK.
This remains a manual-test candidate, with all four deferrals unchanged.

## Remaining final delivery fields

Once signing resumes, record the agreed stable package, certificate fingerprint,
private custody owner/location (never key material), increasing version pair,
reviewed runtime source, build command/toolchain and final APK hashes/sizes.
Then complete final same-ID/same-certificate update preservation and operator
handover using [the handover record](m6-pilot-handover.md). If final identity
changes, there is no approved data-export/migration route from this provisional
app. Preserve its installation/data; do not uninstall it as a migration step.
