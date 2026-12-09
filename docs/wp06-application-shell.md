# WP06 application shell

The root ProviderScope composes the router and the admin authorization contract.
The production authorization implementation is deliberately locked until WP08;
route guards preserve only recognised local admin destinations and never replay a mutation. They are not a substitute for authorization on every protected service
operation. No authentication, event storage, draw, or restoration is implemented
by this shell. Placeholder screens do not claim those features are available.

Presentation depends on application contracts, whose implementations are wired
at the composition boundary. Domain and application contracts do not import
Flutter or database libraries. Widgets have no database write access. The
event catalog is a bounded projection contract; its storage implementation is
deferred to the appropriate event and data packages.

The drawer changes to a persistent panel at 840 logical pixels. Presentation
is outside that shell. Flutter 3.50.2 and the existing Android Gradle and Media3
versions remain the baseline; pubspec.lock locks the resolved Dart packages and
their checksums. Run `flutter pub get --enforce-lockfile`, analysis, tests and a
clean release build with the setup in m1-toolchain-baseline.md. Android results
do not validate iOS: physical iPad and Xcode evidence remain pending issue #4.

## Reproducible Android baseline

- Flutter 3.50.2 stable, framework `7ba05ddf9b7af365a5d690bd7c42718d74a17a75`; Dart 3.14.2 and Microsoft OpenJDK 21.0.8.
- Gradle wrapper 9.5.0, Android Gradle Plugin 9.3.1, Kotlin plugin 2.4.20, Media3 1.11.1, Android minSdk 29. The Flutter SDK selects compile SDK and NDK (28.2.13676358 in the baseline).
- The committed `pubspec.lock` records exact Dart and native-asset package versions and checksums; sqlite3 is configured for sqlite3mc. Build with `flutter pub get --enforce-lockfile`. Android app release and debug unit-test compile/runtime dependency versions are locked in `android/app/gradle.lockfile`; other Gradle configurations and artifact checksums are not covered by that lock. Refresh the four locked configurations deliberately when updating dependencies.
