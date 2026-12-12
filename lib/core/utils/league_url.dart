/// Hosty, które WebView tabeli ligowej może otworzyć (T-10). Musi zgadzać się z
/// `LEAGUE_HOSTS` w backend/app/schemas/v1.py.
const leagueHosts = ['laczynaspilke.pl'];

/// Tylko HTTPS na hoście z allowlisty lub jego subdomenie; reszta jest blokowana.
bool isAllowedLeagueUrl(Uri? uri) {
  if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
    return false;
  }
  final host = uri.host.toLowerCase();
  return leagueHosts.any((h) => host == h || host.endsWith('.$h'));
}
