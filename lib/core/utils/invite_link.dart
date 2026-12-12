final _tokenPattern = RegExp(r'^[A-Za-z0-9_-]{20,512}$');

/// Zwraca token z linku `bklasa://invite/<token>` albo null dla każdego innego URI.
/// Link przychodzi spoza aplikacji (T-09), więc przyjmujemy tylko format tokenu z backendu.
String? inviteTokenFromUri(Uri uri) {
  if (uri.scheme != 'bklasa' || uri.host != 'invite') return null;
  if (uri.pathSegments.length != 1 || uri.hasQuery || uri.hasFragment) {
    return null;
  }
  final token = uri.pathSegments.single;
  return _tokenPattern.hasMatch(token) ? token : null;
}
