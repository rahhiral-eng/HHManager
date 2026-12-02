// Browser-only helpers for the iPhone web app (PWA).
//
// On Android these are empty stubs, so the APK never compiles any web code.
// The real versions live in web_support_web.dart and are picked automatically
// when the app is built with `flutter build web`.
export 'web_support_stub.dart'
    if (dart.library.js_interop) 'web_support_web.dart';
