# WP08 Android vault failure evidence

On 10 December 2026, an isolated profile APK using the WP08 Android database key adapter ran on an Android 16 / API 36 tablet. The test package was separate from the application and previous probes. Its APK SHA-256 was `5feb346caeff02a772b1272505daa92f16dc44ee83a6e012bcbf2007f73a90e3`. It used a synthetic database and no real event or guest information.

The profile-only control verified its isolated package, replaced that package's test wrapping key with an expired key, and observed `KeyExpiredException`. The WP08 adapter then failed with `StoreFailure.keyUnavailable`, and the closed database bytes matched the snapshot taken before replacement. The synthetic test package and fixture were left on the device.

This test exercises replacement and expiry, not permanent invalidation of the original Keystore key. It does not establish backup or transfer behavior. Previous WP07 release-device evidence covers simulated missing and wrong keys, corruption and bounded app-private plaintext and sidecar checks; that evidence has its own stated limits. Physical iPad validation remains deferred.

A separate isolated Android release probe exercised the application startup gate with the production database provider and Android key adapter. Secure storage reached ready state on first launch and after the process was force-stopped and restarted. The test APK SHA-256 was `65d4568a2a0826822d9979be5364f6ca636458f72a17aa10700648d2f01d4717`. This check used a separate synthetic application installation and did not exercise future event services or iOS.
