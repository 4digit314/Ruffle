# WP06 application shell

The root ProviderScope composes the router and the admin authorization contract.
The production authorization implementation is deliberately locked until WP08;
route guards are not a substitute for authorization on every protected service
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
