# Android local pilot runbook

Status: preparation only, updated 17 December 2026. Signing is explicitly deferred by
the operator. No accepted signed pilot is delivered by this document. The
current normal release uses a provisional application ID and debug key.

The [M6 validation record](m6-android-validation.md) now contains passing
30-minute profile-load and installed isolated-release storage, recovery and
startup results. Those synthetic APKs are acceptance probes; use a separately
accepted final artifact for the installation/update steps below.
Remaining release acceptance and signing still prevent pilot sign-off.
The operator removed TalkBack from app requirements on 16 December 2026;
it is no longer an outstanding rehearsal or pilot gate.

Preparation pack: [verified manual-test manifest](m6-manual-test-manifest.md) and
[operator handover/acceptance record](m6-pilot-handover.md). These separate completed
preparation from final pilot delivery; use the final artifact's own manifest once
signing resumes.

## Source integration and installed-build boundary

The [main integration record](m6-main-integration.md) covers PR #42's combined
M6/M8 source. The installed APK below retains its original acceptance evidence;
source/build checks do not establish a new device rehearsal. A new APK needs its
own checksum. Main's unassigned Home uses snowy evening and event fallback is
still. Explicit legacy Winter glow references remain valid; newer saved theme/
lighting keys and native rendering are preserved.

## Current installed manual-test candidate

PR #42 runtime `0caf3b8` is installed as an in-place update for manual testing.
Its [deployment record](m6-main-integration.md#galaxy-deployment-for-manual-testing)
and [manifest](m6-manual-test-manifest.md#current-installed-manual-test-build)
record the checksum and preserved events/completed results. The exact M01-M02
partial-result comparison also passes: ticket 109 acknowledged, 1/3 draws and two
prizes remaining. The tablet is on M01-M02 Results; prior M6 acceptance retains its original
build attribution. Newer Home uses snowy evening and unassigned events use still;
explicit legacy Winter glow references remain valid. All four deferrals remain.

## Original M6 manual-test baseline

The operator requested an ordinary local Ruffle installation after automated
checks, with decoder-budget review and further worst-case checks deferred.
This debug-signed, provisionally identified build is for manual testing;
the signed pilot and update acceptance below remain pending. See the latest
artifact and deployment details in the [M6 validation record](m6-android-validation.md).

The original manual-test revision is `0e2f771` (0.1.0+1), SHA-256
`f5f62335a336934519d469fb4f03568bdd0d05136852994abb67c6b0d0ccd0e9`.
It includes Bluetooth route-loss pause handling between winner sounds, the
engine-lifetime database ownership fix for the restart storage error, Escape
focus fix, event calendar/time pickers and optional location metadata. Three same-process Back/reopen cycles return to Home successfully. The operator passed the focused attended keyboard/form retest
under #21 on 17 December. The tablet has been restored to its captured original
100% text setting. This artifact retains the provisional identity/debug key.
M04 secure lock/unlock, M05 split-screen/resize/OS rotation, M06 physical
Bluetooth disconnect/reconnect with explicit Resume and M07 Home/Back Cancel
now pass. M06 passed on this artifact after correcting interruption handling
between sounds. M10 Stop/supported restoration and M11 completion/reopen now
pass: T3 retains three acknowledged winners in order 2 → 10 → 8. Restoration
limits and ordinary WARM relaunch are recorded in the validation evidence;
M12 also passes on a fresh event with Reduced motion saved before first Play:
the default Winter glow stays still in sampled running/control states, and
draw, winner, Pause/Resume, acknowledgement, Controls and Stop remain usable.
M08 also passes the already-ungranted DND path: Android Settings confirms
Ruffle access off, preflight explains manual preparation, Resume/Spin remain
usable and system DND stays off through Stop. Other checklist and pilot
acceptance gates remain open.

Home and events without assigned media show **Winter glow** automatically.
For an existing background selection, unlock Admin and choose Winter glow in
the relevant media settings. Keep the existing event lock rules: configure
event media before first Play, or create a synthetic event for the rehearsal.
Use the synthetic rehearsal below to test a complete raffle. Verify the scene
freezes during Pause and winner reveal, resumes when appropriate, and stays
still with Reduced motion enabled. Signing, decoder-budget review and further
worst-case automated checks remain deferred.

## Reconciled remaining WP22 evidence

M01–M12 pass; M09 reuses the accepted #21 200% text/touch/physical-keyboard
rehearsal with its original build attribution. M01 records two saved synthetic
guests before first Play on the fresh 101–110/three-prize fixture. M02 records
explicit Home still selection/restoration and normal-motion Winter glow freezing
for Pause/winner reveal, resuming after Resume/acknowledgement. The app is left
on stopped M01-M02 Results: ticket 109 acknowledged once, 1/3 draws.
Scoped AC10/AC13/AC16 pass. #22 is Blocked on explicitly operator-deferred M13 OEM transfer (no disposable
destination), decoder-budget review and further worst-case automated checks
(AC12 remains open). Signing remains deferred under #23. No existing event/run
should be reset. Overall #22/M6 remain open.

M13 represents replacing the source tablet using an OEM transfer flow: protected
Ruffle event/guest/media records must not become readable on the destination.
Use synthetic source data and a disposable destination. Backup Manager refusal
alone is insufficient evidence; do not clear/uninstall the source or export keys.
This app does not promise portable backup or migration recovery.

## Release manifest

Complete these fields from the final accepted artifact, after WP21/WP22 pass:

| Field | Required evidence |
| --- | --- |
| Source | Reviewed commit and build commands |
| Toolchain | Flutter/Dart/JDK/Android/NDK versions and locked dependencies |
| Identity | Agreed stable application ID and certificate SHA-256 fingerprint |
| Version | Version name and increasing version code |
| Artifact | APK filename, size and SHA-256 checksum |
| Device support | Tested tablet firmware and capability limits |
| Acceptance | Links to accessibility, security, recovery, offline and performance results |
| Key custody | Owner and secure storage location, recorded privately; never the key/password |

The APK signing key and encrypted-database key have separate purposes. Retain
the pilot signing key securely for updates. Android Keystore protects the
database key on the tablet; the APK signing key cannot decrypt event data.
Keep signing material, device identifiers and event data outside the repository.

## Install and update

1. Use only the accepted APK and verify its SHA-256 against the manifest. Confirm
   the application ID, version code and signing fingerprint using the local
   Android SDK's APK inspection/signature tools before installation.
2. If updating, first inspect the installed app's version and certificate. The
   application ID and signing certificate must match, and the version code must
   increase. Record synthetic rehearsal event/result counts in the private test
   record before updating.
3. Connect the authorised tablet using USB debugging, or use its supported local
   APK installation flow. Document any installation restriction actually shown
   by the Samsung firmware. Do not disable unrelated security controls.
4. For an ADB update, use `adb -s <device> install -r <accepted.apk>`. Select the
   device locally; never put its identifier into a public command transcript.
5. If installation reports a signature/version conflict, stop and compare the
   manifests. Do not uninstall or clear storage as a workaround: that can destroy
   the local database and its key. The provisional app and final pilot can have
   different identities; there is no approved export/import migration between
   them.
6. Open the app, authenticate normally when requested and verify the previous
   synthetic events, guests, draw order, pending result and remaining-prize
   count. Record the installed version and acceptance APK checksum.

Update acceptance requires two builds with the final same ID and certificate,
with synthetic data created in the older build. Installing the same current
APK twice does not establish version-to-version update acceptance.

A guarded isolated rehearsal is available in `scripts/Test-M6Update.ps1` with
`tool/m6_update_probe.dart`. It checks a version-code 1 → 2 replacement and a
cold relaunch using the existing provisional/debug signing configuration.
It preserves synthetic encrypted event/guest/media/settings and draw state,
including an unacknowledged winner, without touching the ordinary manual-test
app. See the [M6 validation record](m6-android-validation.md) for execution results.
This supports the installation/update procedure; final stable-ID/signing
acceptance remains deferred under #23.

## Synthetic rehearsal

1. Create an event dated today in its selected time zone, with a test organiser,
   capacity two, three prizes and ticket ranges 101–200 and 301–350. These give
   150 eligible tickets; guest registration does not map guests to tickets.
2. Register synthetic guests before first Play. Verify that registration cannot
   expose the full roster or exceed capacity. Check a repeated submission does
   not create an accidental duplicate.
3. Choose bundled media, then import an authorised local synthetic image/video
   through Android's document picker. Preview it and check the offline media
   settings. Imported media remains local and encrypted.
4. Check speaker/headset routing manually and prepare the presentation. Sound and
   Do Not Disturb controls are manual where the device reports them unsupported.
   Keep the visual winner usable with sound disabled.
5. Start Play, draw once and note the committed ticket. Pause, explicitly Resume,
   Stop and reopen the existing raffle through Resume. Confirm the same result,
   prize count and ticket pool; do not start a replacement event to hide a defect.
6. Finish the three prizes and inspect ordered saved results. Spin must be
   unavailable once complete. Reopening or stopping must not reset winners.
7. For a later pilot artifact, repeat applicable enlarged-text and portrait,
   landscape/split-screen controls checks when its changes require them. Android
   #21 touch/physical-keyboard acceptance is already recorded for its original
   build; this is not an outstanding M6 rehearsal on the current baseline.
   Automated semantics are supporting evidence only.

## Recovery and offline checks

Use synthetic data only. Verify background/return, lock/unlock, rotation and
split-screen return preserve pending winners and require explicit Resume where
appropriate. A host-controlled force-stop test belongs in the acceptance record;
ordinary operators should use Stop. Never use database edits or resets to fix a
pending result.

Perform the full rehearsal with network connectivity disabled using an agreed
test window, then restore the tablet's prior network state. Independently inspect
the final release manifest/traffic and backup/transfer exclusions; airplane mode
alone proves neither privacy nor backup exclusion. M13 OEM device transfer is explicitly deferred because no destination device is
available. It remains unpassed; deferral is not acceptance of a limitation.

The performance record must include 100,000-ticket initialisation, at least
1,000 committed draws under media load and a separate 30-minute session at the
documented 60 Hz baseline. Record frame percentiles, missed frames, sampled/peak
memory limits and thermal trend. Profile evidence must be labelled; release
storage and durability checks must use an installed release build.

## Data-loss policy and support

Events are archived rather than permanently deleted. This version provides no
portable backup/export, cloud recovery, result reset or redraw. Uninstalling,
clearing app storage, losing the device or losing/invalidation of its database
key can make records permanently unavailable. Do not promise recovery from an
APK reinstall, signing key or operating-system backup.

For a storage, authentication or recovery error, stop the affected operation and
retain the installed app and its data. Record the visible error, app version and
the action that preceded it privately. Do not publish guest names, imported media,
database files, encryption material, device identifiers or raw device logs in a
public issue. Do not replace an unreadable database with an empty one.

## Handover gate

WP21 is accepted for Android. WP23 remains blocked until WP22 is accepted, signing custody is agreed,
the signed artifact/manifest is delivered, install/update preservation passes and
the operator accepts the rehearsal on the tablet. iOS acceptance is separate.
The parallel themed-animation feasibility investigation changes none of these
gates until an implementation is approved and integrated; any later presentation
change needs applicable performance/accessibility regression evidence.
