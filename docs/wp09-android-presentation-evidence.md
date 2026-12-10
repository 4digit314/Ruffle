# WP09 Android presentation probe

On 10 December 2026, an isolated profile APK exercised the Android presentation platform on the connected Android tablet. The package was distinct from the installed application and used no event or guest data. The APK SHA-256 was `646fd38951031be351cb3b9c25533337b2c3c4ecf120d9e746d9205bd441f8ed`.

The probe captured the window brightness and keep-awake state, applied its overrides, verified that an incorrect ownership token could not restore the brightness, and restored both settings to their captured values. The probe reported success, and it passed again after force-stop and relaunch following completed restoration. The isolated test package remains installed. The existing application was not replaced.

The first probe did not establish release-mode, DND, audio, rotation, split-screen, force-stop during an active override or iPad acceptance. DND remains a manual path. Full lifecycle and interruption scenarios remain to be exercised with the production presentation flow.

A second isolated profile APK (SHA-256 `5f74ac853991adf16cc1b378fa351a60514a4edd9eef5fa8a9559a4797feb556`) exercised the revised ownership checks. It was force-stopped while its brightness and keep-awake overrides were active; after relaunch, the brightness window baseline matched the initial baseline, and the probe verified token-conflict handling and restored both settings. This checks Android window behavior only; it does not exercise persisted session recovery or winner state across force-stop. The second isolated test package also remains installed.
