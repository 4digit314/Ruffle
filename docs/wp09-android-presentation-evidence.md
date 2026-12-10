# WP09 Android presentation probe

On 10 December 2026, an isolated profile APK exercised the Android presentation platform on the connected Android tablet. The package was distinct from the installed application and used no event or guest data. The APK SHA-256 was `646fd38951031be351cb3b9c25533337b2c3c4ecf120d9e746d9205bd441f8ed`.

The probe captured the window brightness and keep-awake state, applied its overrides, verified that an incorrect ownership token could not restore the brightness, and restored both settings to their captured values. The probe reported success, and it passed again after force-stop and relaunch following completed restoration. The isolated test package remains installed. The existing application was not replaced.

This does not establish release-mode, DND, audio, rotation, split-screen, force-stop during an active override or iPad acceptance. DND remains a manual path. Full lifecycle and interruption scenarios remain to be exercised with the production presentation flow.
