// Saves a file for the user. On the website it starts a browser download.
// Elsewhere it returns false and the caller falls back to copying the text.
export 'file_download_stub.dart' if (dart.library.js_interop) 'file_download_web.dart';
