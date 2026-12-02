{{flutter_js}}
{{flutter_build_config}}

// Load the app without Flutter's own (deprecated) service worker.
// Offline support comes from rentavya_sw.js, registered in index.html.
_flutter.loader.load();
