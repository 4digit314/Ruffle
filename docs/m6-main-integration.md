# PR #42 integration with main

17 December 2026. Main input 7d7ac3d; M6 input cfa8010. The operator authorised
conflict resolution while preserving newer theme work.

## Resolution

- MainActivity registers both M6 engine-lifetime database ownership and M8
  WinterEffects/native controls. Each isolated test control retains its own
  package/build guards.
- MediaSurface keeps main's complete theme catalogue/router, foreground/ticker
  suspension, native/video paths, celebration routing and playlist behaviour.
  Unassigned Home remains ruffle.winter.v1.evening; unassigned event fallback
  remains ruffle.still. No saved assignments/defaults are rewritten.
- Explicit legacy ruffle.winter still renders WinterGlow using the combined
  frozen state, including lifecycle suspension. Catalogue count is 197: all
  191 M8 choices, five other legacy entries and the M6 compatibility entry.
  Artwork, posters, lighting keys and newer scenes remain unchanged from main.
- Presentation tests retain both M6 three-size/200% keyboard/Escape/repeat/
  duplicate interruption coverage and main's celebration assertion/resizing test.
  The media regression covers newer Home, event fallback, explicit legacy Winter
  glow, still precedence and reveal freeze.
- Refreshed shared runtime hashes and their generator, including the legacy
  renderer. Catalogue/poster bytes are unchanged. Corrected stale conflict/default
  documentation, mixed README encoding and literal newline formatting in the
  validation header.

## Validation

- Flutter analysis of lib/test/integration_test/tool: no issues.
- Focused functional Flutter tests: **26 passed** across legacy/new theme defaults,
  all catalogue/saved-key/lighting identities, asset decoding, scene routing,
  playlist suspension, presentation keyboard/repeat/interruption/celebration,
  event controls and platform adapters.
- Android JVM tests: **15 passed**, zero failures/errors, including five database
  owner registry tests. Command: gradlew testDebugUnitTest
  -Ptarget-platform=android-arm64. Initial attempts used a nonexistent release
  unit-test variant and then an unlocked default multi-ABI debug target; the
  corrected invocation preserves strict main dependency locks unchanged.
- Ordinary all-ABI release: flutter build apk --release --no-pub, **passed** in
  227.2 seconds. Existing provisional/debug signing configuration unchanged.
- Package audit: **191 posters, 50 base keys, eight source/rights packs** verified.
  Main theme art/catalogue/scenes/host/native effect paths match main exactly.
- Formatting, **66 local documentation links** and git whitespace checks pass.

Candidate APK: 0.1.0+1, com.example.ruffle, **74,386,191 bytes**,
SHA-256 **a55573e60aa2da2d4192a28eb5722de2c6f9ad89ea8d47a31c2289c3899a6d31**. Min/target SDK 29/36,
arm64-v8a/armeabi-v7a/x86_64. Valid existing certificate fingerprint matches the
installed M6 baseline's recorded debug certificate. DEX contains the production
database-owner and winter native channels; M6/M8 isolated test channels are absent.
The APK is retained locally as ignored m6-main-integrated-release.apk; it was
not installed, published or accepted as a final pilot.

Build warnings retain the existing AGP/Android deprecations and Cupertino icon
font-family warning; the build exits zero. These ordinary functional/build checks
do not resume decoder-budget review, worst-case/soak checks or CI. Dependency
locks, approved theme assets and final signing setup are unchanged.

## Acceptance boundaries

No device install, app-data clear, key/credential change or final signing
configuration is part of this integration. Installed manual-test runtime 0e2f771
retains its own manifest and observations. Prior M6/M8 device results are not
relabelled as a new combined-build rehearsal. No new theme artwork was authored.

Signing, M13 OEM transfer, decoder-budget review and further worst-case checks
remain explicitly deferred. #22/#23/M6 remain open/Blocked. TalkBack remains
removed and main's indefinite iOS deferral is preserved. PR stays draft/unmerged.
