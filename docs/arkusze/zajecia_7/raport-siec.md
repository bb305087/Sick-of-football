# Raport: komunikacja sieciowa — Sick of Football

## 1.1 Mapa połączeń

| Połączenie | Domena | Co wysyłamy | Protokół | Uwierzytelnienie | Problem | Decyzja i źródło |
|---|---|---|---|---|---|---|
| API aplikacji | Host ustawiany przez `API_BASE_URL`; domyślnie `127.0.0.1:8000` lub emulator Androida `10.0.2.2:8000` | Logowanie i rejestracja: e-mail, hasło, imię i nazwisko; dalej m.in. profil, wydarzenia, obecność, taktyki, zdjęcie profilowe i raporty medyczne | Schemat wynika z adresu bazowego; domyślne adresy developerskie używają HTTP | Access token w nagłówku `Authorization: Bearer`; refresh token w treści żądań odświeżenia i wylogowania | Android ma `usesCleartextTraffic="true"`, a domyślna konfiguracja klienta używa HTTP. Przeniesienie takiego ustawienia do wdrożenia narażałoby dane na podsłuch | Wdrożenie konfigurować z `API_BASE_URL=https://…`; wyłączyć HTTP w release. Źródła: `lib/core/constants/api_constants.dart:4-23`, `lib/data/datasources/api_client.dart:68-71,177-186`, `android/app/src/main/AndroidManifest.xml:2,14`, `backend/README.md` |
| Logowanie / dostawca tożsamości | To samo API aplikacji; brak zewnętrznego dostawcy OAuth w bezpośrednich zależnościach | E-mail i hasło do `/api/auth/login`; rejestracja wysyła również dane profilu oraz token zaproszenia dla zawodnika | Jak dla API | Po logowaniu API zwraca tokeny; access token trafia do kolejnych chronionych żądań | Nie znaleziono integracji z zewnętrznym dostawcą logowania; połączenie z API nadal zależy od bezpiecznej konfiguracji TLS | Pozostawić uwierzytelnianie w API; nie wysyłać tokenów w URL. Źródła: `lib/data/repositories/auth_repository.dart:14-61`, `lib/data/datasources/api_client.dart:177-186` |
| Analityka i raporty awarii | Nie stwierdzono osobnej domeny w przeglądanych bezpośrednich zależnościach | Brak zidentyfikowanych zdarzeń analitycznych lub raportów awarii | Nie dotyczy | Nie dotyczy | Sam brak bezpośredniej zależności nie wyklucza ruchu z zależności tranzytywnych ani przyszłej integracji | Przed wydaniem sprawdzić zależności tranzytywne i ruch release. Źródło: `pubspec.yaml:36-42` |
| Inne SDK (mapy, płatności) | Nie stwierdzono bezpośredniego SDK map ani płatności | Brak zidentyfikowanych żądań | Nie dotyczy | Nie dotyczy | Nie potwierdzono ruchu pochodzącego z bibliotek zewnętrznych w gotowym buildzie | Każde dodane SDK dopisać do mapy połączeń i sprawdzić jego żądania. Źródło: `pubspec.yaml:36-42` |
| WebView | Nie stwierdzono bezpośredniej zależności WebView | Brak zidentyfikowanego ruchu WebView | Nie dotyczy | Nie dotyczy | Nie wykonano inspekcji gotowego buildu | Przy dodaniu WebView wskazać dozwolone hosty i osobno sprawdzić nawigację. Źródło: `pubspec.yaml:36-42` |

„Co wysyłamy” obejmuje dane widoczne w kodzie klienta; nie oznacza, że każdy
typ danych jest wysyłany w każdym żądaniu. Przykładowo zdjęcie profilowe
przesyłane jest jako Base64 razem z typem zawartości.

## 1.2 Scenariusze do sprawdzenia

| Scenariusz | Co powinno się stać | Co dzieje się u nas | Jak sprawdziliśmy |
|---|---|---|---|
| Publiczne Wi-Fi z podsłuchem | Wdrożenie używa HTTPS, a dane logowania i tokeny nie są czytelne dla obserwatora sieci | Backend opisuje wdrożenie HTTPS, ale klient domyślnie wskazuje developerskie HTTP. Nie potwierdzono konfiguracji adresu release ani ruchu na urządzeniu | Przegląd `api_constants.dart` i `backend/README.md`; test proxy na buildzie release pozostaje do wykonania |
| Proxy z własnym certyfikatem CA | Nieznany certyfikat nie powinien być akceptowany; poprawna konfiguracja TLS powinna być wymagana | W kodzie nie znaleziono callbacku akceptującego dowolny certyfikat. Wyjątek self-signed jest ograniczony do debug, hostów lokalnych i portu 8443; zachowanie wobec CA dodanego przez użytkownika nie zostało przetestowane | Przegląd `api_client_factory_io.dart:12-29`; sprawdzić osobno debug/release i platformy |
| Certyfikat dodany przez użytkownika | Aplikacja stosuje zaufanie TLS platformy zgodnie z jej konfiguracją; ewentualne zaufanie do CA użytkownika należy potwierdzić testem | Brak własnej listy CA lub jawnego wyjątku dla certyfikatów użytkownika w kodzie. Wynik może zależeć od platformy i jej konfiguracji | Przegląd fabryki klienta; test na Androidzie i iOS z kontrolowanym CA pozostaje do wykonania |
| Zapytanie przez `http://` | W buildzie produkcyjnym ruch powinien zostać odrzucony; HTTP może być używane wyłącznie w kontrolowanym środowisku developerskim | Domyślne adresy są HTTP. Android manifest zezwala na cleartext dla aplikacji; konfiguracja iOS nie zawiera jawnego wyjątku ATS | Przegląd `api_constants.dart:14-23`, `AndroidManifest.xml:14` oraz `ios/Runner/Info.plist`; zachowanie release wymaga testu |
| Serwer wymienia certyfikat | Połączenie działa dla prawidłowego certyfikatu zaufanego CA; nieprawidłowy certyfikat zostaje odrzucony | W release nie znaleziono własnego pinningu ani callbacku omijającego walidację. Nie wykonano testu wymiany certyfikatu | Przegląd `api_client_factory_io.dart:18-29`; sprawdzić certyfikat poprawny, wygasły i niezaufany |
| Token lub dane w adresie URL | Sekrety i dane użytkownika nie powinny trafiać do URL, historii ani logów serwera | Access token jest dodawany do nagłówka; refresh token wysyłany jest w treści żądania. Nie stwierdzono tokenu w query string w przejrzanym kliencie | Przegląd `api_client.dart:177-186` i `auth_repository.dart:14-70`; sprawdzić także logi proxy/backendu |
| Przekierowanie na obcą domenę | Żądanie z tokenem nie powinno ujawniać danych innemu hostowi | Kod klienta nie definiuje listy dozwolonych hostów ani własnej obsługi przekierowań. Nie ustalono zachowania na rzeczywistym łańcuchu przekierowań | Przegląd konstrukcji żądania w `api_client.dart:68-75`; test kontrolowany z proxy pozostaje do wykonania |
| Ruch z SDK i WebView | Każde połączenie biblioteki powinno być ujęte w mapie i ograniczone do uzasadnionych hostów | Bezpośrednie zależności nie wskazują SDK analitycznego, map, płatności ani WebView; ruch zależności tranzytywnych i gotowego buildu nie był przechwytywany | Przegląd `pubspec.yaml:36-42`; wykonać inspekcję ruchu release |

## 1.3 Konfiguracja sieci

| Ustawienie | U nas teraz (plik:linia) | Docelowo | Uzasadnienie i źródło |
|---|---|---|---|
| Ruch bez szyfrowania (HTTP) | Domyślne adresy API są HTTP; Android zezwala na cleartext: `lib/core/constants/api_constants.dart:14-23`, `android/app/src/main/AndroidManifest.xml:14` | HTTPS w release; HTTP wyłącznie w lokalnym development. Wyłączyć cleartext w konfiguracji release | Logowanie i tokeny nie mogą być przesyłane jawnie w niezaufanej sieci. Konfiguracja HTTPS wdrożenia: `backend/README.md` |
| Zaufane urzędy certyfikacji | Klient używa `http.Client()` w zwykłym przypadku; brak własnego magazynu CA: `lib/data/datasources/api_client_factory_io.dart:18-20` | Pozostawić walidację certyfikatu platformy; w produkcji korzystać z certyfikatu wystawionego przez zaufane CA | Nie dodawać ogólnego obejścia błędów certyfikatu. Źródło: Dart `HttpClient.badCertificateCallback` |
| Certyfikaty dodane przez użytkownika | Brak jawnej obsługi własnego CA aplikacji; zachowanie zależy od platformy i nie zostało zweryfikowane | Zdecydować na podstawie testu platformowego; nie akceptować certyfikatów przez callback bez ograniczeń | Test z CA użytkownika jest wymagany, zanim zostanie opisane zachowanie aplikacji |
| Pinning — czy i dla których domen | Nie znaleziono implementacji pinningu | Na ten moment nie włączać bez planu rotacji i zapasowego klucza; ponownie ocenić przy wymaganiach wdrożeniowych | Pinning może unieruchomić klientów po rotacji certyfikatu. Źródło: OWASP MASVS-NETWORK |
| Zapasowy pin i plan wymiany | Brak, ponieważ pinning nie jest wdrożony | Jeśli zostanie podjęta decyzja o pinningu, udokumentować zapasowy pin, rotację i procedurę awaryjną przed wdrożeniem | Wymiana certyfikatu nie może wymagać pilnego wydania aplikacji bez planu awaryjnego |
| Różnice między debug a release | `ALLOW_SELF_SIGNED_CERTS` domyślnie jest wyłączone; wyjątek działa tylko dla debug, lokalnych hostów i portu 8443: `api_constants.dart:8-11`, `api_client_factory_io.dart:12-29`. Manifest Androida zezwala na HTTP bez rozdzielenia debug/release | Zachować wyjątek self-signed tylko dla lokalnego debug; wyłączyć HTTP w release i zweryfikować konfigurację wynikowego buildu | Debugowy wyjątek TLS jest ograniczony, ale deklaracja cleartext w głównym manifeście obejmuje też release |
| Logowanie ruchu sieciowego | Klient Flutter nie loguje jawnie żądań w przejrzanym kodzie; dokumentacja backendu deklaruje logowanie metody, ścieżki, statusu i czasu bez treści, query stringów, nagłówków autoryzacji i danych wrażliwych | Nie logować haseł, tokenów, treści żądań ani danych medycznych; zachować redakcję po stronie serwera | Sprawdzić konfigurację logów wdrożeniowych i proxy. Źródło: `backend/README.md` |

## 1.4 Decyzje

1. **Wymusić HTTPS w release.** Usunąć `usesCleartextTraffic="true"` z konfiguracji
   produkcyjnej Androida i pozostawić ewentualne HTTP wyłącznie w konfiguracji
   developerskiej. Źródła: `android/app/src/main/AndroidManifest.xml:14`,
   `lib/core/constants/api_constants.dart:14-23`.
2. **Nie rozszerzać wyjątku dla self-signed.** Obecna obsługa certyfikatu
   developerskiego jest ograniczona do debug i lokalnego hosta; nie przenosić jej
   do release. Źródło: `lib/data/datasources/api_client_factory_io.dart:12-29`.
3. **Nie wdrażać pinningu bez planu rotacji.** Najpierw ustalić domeny, zapasowy
   pin, procedurę wymiany i test awaryjny. Źródło: OWASP MASVS-NETWORK.
4. **Dodać kontrolę konfiguracji w CI.** Build release powinien używać adresu
   `https://`, nie dopuszczać cleartext i nie zawierać ścieżki akceptującej
   dowolny certyfikat.
5. **Uzupełnić dowody testowe.** Na buildzie release przechwycić ruch i sprawdzić
   publiczne Wi-Fi, certyfikat niezaufany/wymieniony, HTTP, przekierowanie na
   inny host oraz brak sekretów w URL i logach. Wyników tych testów nie oznaczono
   w raporcie jako wykonanych.

## Źródła

- Kod klienta: `lib/data/datasources/api_client.dart`,
  `lib/data/datasources/api_client_factory_io.dart`,
  `lib/core/constants/api_constants.dart`.
- Konfiguracja platform: `android/app/src/main/AndroidManifest.xml`,
  `ios/Runner/Info.plist`.
- Konfiguracja i logowanie backendu: `backend/README.md`.
- Zależności: `pubspec.yaml`.
- OWASP MASVS: <https://mas.owasp.org/MASVS/>
- Dart `HttpClient.badCertificateCallback`:
  <https://api.dart.dev/dart-io/HttpClient/badCertificateCallback.html>
