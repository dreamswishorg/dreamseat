// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:js' as js;

/// Clears redirect query parameters (such as `code`) from the web browser URL
/// after successful OAuth logins, avoiding stale PKCE exchanges on page reloads.
void clearUrlParams() {
  try {
    final href = html.window.location.href;
    final uri = Uri.parse(href);
    if (uri.queryParameters.isNotEmpty) {
      final cleanUri = uri.replace(queryParameters: {});
      html.window.history.replaceState(null, '', cleanUri.toString());
    }
  } catch (_) {
    // Safely swallow any environment-related exceptions on web platforms
  }
}

/// Checks if there is an active Supabase session stored in browser localStorage.
bool hasSessionInLocalStorage() {
  try {
    final localStorage = html.window.localStorage;
    for (final key in localStorage.keys) {
      if (key.startsWith('sb-') && key.endsWith('-auth-token')) {
        final val = localStorage[key];
        if (val != null && val.isNotEmpty && val != 'null') {
          return true;
        }
      }
    }
  } catch (_) {}
  return false;
}

/// Triggers a browser file download using Blob and AnchorElement.
void downloadFile({
  required String content,
  required String fileName,
  String mimeType = 'text/csv',
}) {
  try {
    final bytes = const Utf8Encoder().convert(content);
    downloadBytes(bytes: bytes, fileName: fileName, mimeType: mimeType);
  } catch (_) {}
}

/// Triggers a browser file download with raw bytes.
void downloadBytes({
  required List<int> bytes,
  required String fileName,
  required String mimeType,
}) {
  try {
    final blob = html.Blob([bytes], mimeType);
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.AnchorElement(href: url)
      ..setAttribute("download", fileName)
      ..click();
    html.Url.revokeObjectUrl(url);
  } catch (_) {}
}

/// Requests a Google ID token directly on the current origin (savereats.com)
/// via Google Identity Services so Google shows "SaverEats" instead of supabase.co.
Future<({String idToken, String rawNonce})?> requestWebGoogleIdToken({
  required String clientId,
}) async {
  if (clientId.isEmpty) return null;
  final fn = js.context['saverEatsGoogleSignIn'];
  if (fn == null) return null;

  final completer = Completer<({String idToken, String rawNonce})?>();
  void onSuccess(String idToken, String rawNonce) {
    if (!completer.isCompleted) {
      completer.complete((idToken: idToken, rawNonce: rawNonce));
    }
  }

  void onError(String message) {
    if (!completer.isCompleted) {
      if (message == 'cancelled') {
        completer.complete(null);
      } else {
        completer.completeError(Exception(message));
      }
    }
  }

  try {
    js.context.callMethod('saverEatsGoogleSignIn', [
      clientId,
      onSuccess,
      onError,
    ]);
  } catch (e) {
    if (!completer.isCompleted) completer.complete(null);
  }

  return completer.future.timeout(
    const Duration(minutes: 2),
    onTimeout: () => null,
  );
}
