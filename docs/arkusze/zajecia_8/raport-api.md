# Raport: backend i API — Sick of Football

## 1.1 Mapa endpointów

| Endpoint | Metoda | Kto może wywołać | Czyje dane / skąd pochodzi ID | Problem lub decyzja | Dowód |
|---|---|---|---|---|---|
| `/api/health` | GET | Każdy | Stan API i połączenia z bazą; ID brak | Publiczny health check; nie zwraca danych domenowych. | `main.py:116` |
| `/api/auth/login` | POST | Każdy, z danymi logowania | Konto wskazane e-mailem; limit 10/min na adres IP | Limit istnieje; zweryfikować konfigurację limitera za proxy. | `main.py:121-157` |
| `/api/auth/register` | POST | Każdy | Nowe konto; klub przypisany tylko przez token zaproszenia | Rejestracja nadaje rolę zawodnika. Sprawdzić politykę samodzielnej rejestracji i limitowanie. | `main.py:158-189` |
| `/api/auth/me` | GET | Zalogowany użytkownik | Własny profil; ID z `sub` tokenu | DTO `UserOut` ogranicza pola odpowiedzi. | `main.py:190-192`; `api/deps.py:14-34` |
| `/api/auth/me` | PATCH | Zalogowany użytkownik | Własny profil; ID z tokenu | Kod przypisuje wyłącznie pola z `ProfileUpdateIn`; sprawdzić próbę nadpisania roli w teście. | `main.py:194-205` |
| `/api/profile/photo` | GET | Zalogowany użytkownik | Własne zdjęcie; ID z `user.id` | Dane ograniczone do właściciela; brak dostępu po ID z żądania. | `main.py:208-218` |
| `/api/profile/photo` | PUT | Zalogowany użytkownik | Własne zdjęcie; ID z `user.id`, zawartość z body | Jest walidacja typu, Base64 i rozmiaru do 700 KB; sprawdzić dodatkowe ograniczenia formatu pliku. | `main.py:221-246` |
| `/api/auth/refresh` | POST | Posiadacz refresh tokenu | Sesja wskazana digestem tokenu | Rotacja tokenu i sprawdzenie użytkownika; token nie jest pobierany z URL. | `main.py:249-276` |
| `/api/auth/logout` | POST | Posiadacz refresh tokenu | Rodzina sesji wskazana tokenem | Operacja unieważnia rodzinę refresh tokenów; żądanie nie wymaga access tokenu. | `main.py:279-287` |
| `/api/auth/password` | POST | Zalogowany użytkownik | Własne konto; ID z tokenu | Weryfikuje bieżące hasło i unieważnia istniejące sesje. | `main.py:290-304` |
| `/api/events` | GET | Członek klubu | Wydarzenia własnego klubu; klub z tokenu | Zapytanie filtruje po `club_id`; brak testu odczytu między klubami. | `main.py:307-312` |
| `/api/events` | POST | Trener klubu | Nowe wydarzenie; `club_id` i autor z tokenu | Zawodnik jest blokowany przez `require_coach`. | `main.py:314-320`; `api/deps.py:36-40` |
| `/api/events/{event_id}/attendance` | POST | Członek klubu | Własna obecność na wydarzeniu klubu; `user_id` z tokenu, wydarzenie z URL | Wydarzenie jest sprawdzane w zakresie klubu; użytkownik nie podaje ID właściciela. | `main.py:323-339`; `services/scoping.py` |
| `/api/tactics` | GET | Członek klubu | Taktyki własnego klubu; klub z tokenu | Zawodnik widzi tylko opublikowane taktyki; coach może widzieć wszystkie. | `main.py:342-350`; `test_api.py:158-168` |
| `/api/tactics` | POST | Trener klubu | Nowa taktyka klubu; klub i autor z tokenu | Dostęp rolowy po stronie serwera. | `main.py:352-359` |
| `/api/tactics/{tactic_id}` | PUT | Trener klubu | Taktyka własnego klubu; ID z URL, klub z tokenu | Odczyt obiektu przechodzi przez helper ograniczający klub. | `main.py:362-369`; `services/scoping.py` |
| `/api/tactics/{tactic_id}` | DELETE | Trener klubu | Taktyka własnego klubu; ID z URL, klub z tokenu | Dostęp rolowy i zakres klubu sprawdzane po stronie serwera. | `main.py:372-378`; `services/scoping.py` |
| `/api/team/members` | GET | Członek klubu | Członkowie własnego klubu; klub z tokenu | E-mail członków zwracany tylko coachowi (jak w v1). | `main.py:381-386` |
| `/api/team/members/{member_id}` | DELETE | Trener klubu | Członek własnego klubu; ID z URL, klub z tokenu | Zapytanie ogranicza członka do klubu; trener nie może usunąć siebie. | `main.py:389-399` |
| `/api/invitations` | GET | Trener klubu | Zaproszenia własnego klubu; klub z tokenu | Zakres klubu jest filtrowany; odpowiedź nie zawiera surowego tokenu. | `main.py:402-407` |
| `/api/invitations/{invitation_id}` | DELETE | Trener klubu | Zaproszenie własnego klubu; ID z URL, klub z tokenu | Zaproszenie obcego klubu zwraca 404. | `main.py:410-418` |
| `/api/medical-reports` | GET | Trener klubu | Raporty medyczne własnego klubu; klub z tokenu | Dane szczególnie wrażliwe; dostęp jest coach-only. Test zawodnika oczekuje 403. | `main.py:421-426`; `test_api.py:120-128` |
| `/api/medical-reports` | POST | Trener klubu | Raport gracza tego samego klubu; `player_id` z body, klub z tokenu | Backend sprawdza członkostwo gracza w klubie trenera. | `main.py:429-439` |
| `/api/medical-reports/{report_id}` | DELETE | Trener klubu | Raport medyczny własnego klubu; ID z URL, klub z tokenu | Zapytanie ogranicza raport do klubu. | `main.py:442-451` |
| `/api/invitations` | POST | Trener klubu | Nowe zaproszenie; klub i twórca z tokenu | Surowy token jest zwracany tylko przy tworzeniu; sprawdzić limity tworzenia zaproszeń. | `main.py:454-461` |
| `/api/devices` | POST | Zalogowany użytkownik | Token urządzenia z body; właściciel ustawiany na `user.id` | Powtórne użycie tokenu urządzenia przypisuje go do bieżącego konta; sprawdzić zamierzone zachowanie. | `main.py:464-477` |
| `/api/devices/{token}` | DELETE | Zalogowany użytkownik | Własne urządzenie; token z URL oraz `user_id` z tokenu | DELETE filtruje jednocześnie po tokenie urządzenia i właścicielu. | `main.py:480-489` |
| `/api/v1/health` | GET | Każdy | Stan aplikacji; ID brak | Publiczny health check bez danych domenowych. | `api/v1.py:63-65` |
| `/api/v1/auth/register-coach` | POST | Każdy | Nowy klub i konto coach; dane z body | Publiczny endpoint tworzy rolę coach. Potwierdzić, czy samodzielne tworzenie klubów jest wymagane. | `api/v1.py:68-88` |
| `/api/v1/auth/register-player` | POST | Każdy | Nowe konto zawodnika; klub z zaproszenia w body | Zaproszenie jest weryfikowane po hashu, terminie i liczbie użyć. | `api/v1.py:91-125` |
| `/api/v1/auth/login` | POST | Każdy, z danymi logowania | Konto wskazane e-mailem | Limit 10/min na adres IP, jak na `/api/auth/login`. | `api/v1.py:128-160` |
| `/api/v1/auth/refresh` | POST | Posiadacz refresh tokenu | Sesja wskazana digestem tokenu | Rotuje token i weryfikuje jego ważność oraz użytkownika. | `api/v1.py:163-194` |
| `/api/v1/auth/logout` | POST | Posiadacz refresh tokenu | Rodzina sesji wskazana tokenem | Unieważnia sesję; access token nie jest wymagany. | `api/v1.py:197-208` |
| `/api/v1/auth/logout-all` | POST | Zalogowany użytkownik | Wszystkie sesje własnego konta; ID z tokenu | Dostęp wyłącznie do sesji bieżącego użytkownika. | `api/v1.py:211-223` |
| `/api/v1/auth/change-password` | POST | Zalogowany użytkownik | Własne konto; ID z tokenu | Sprawdza stare hasło i unieważnia refresh tokeny. | `api/v1.py:226-248` |
| `/api/v1/users/me` | GET | Zalogowany użytkownik | Własny profil; ID z tokenu | Odpowiedź korzysta z `UserMe`, nie zawiera hasha hasła. | `api/v1.py:252-254`; `schemas/v1.py:15-23` |
| `/api/v1/users/me` | PATCH | Zalogowany użytkownik | Własny profil; ID z tokenu | Aktualizuje wyłącznie `full_name`; `StrictInput` odrzuca nadmiarowe pola. | `api/v1.py:257-264`; `schemas/v1.py:15-22, 53-55` |
| `/api/v1/club` | GET | Członek klubu | Dane własnego klubu; `club_id` z tokenu | Zapytanie ograniczone do klubu użytkownika. | `api/v1.py:268-275` |
| `/api/v1/club` | PATCH | Trener klubu | Dane własnego klubu; `club_id` z tokenu | Coach-only; do aktualizacji jawne pola DTO. | `api/v1.py:279-292` |
| `/api/v1/club/members` | GET | Członek klubu | Lista członków własnego klubu; klub z tokenu | E-mail zwracany tylko coachowi; walidowany limit i offset. | `api/v1.py:295-308` |
| `/api/v1/events` | GET | Członek klubu | Wydarzenia własnego klubu; klub z tokenu | Zapytanie ograniczone do klubu; `limit` 1–100, `offset` 0–10000 (422 poza zakresem). | `api/v1.py:311-321` |
| `/api/v1/events` | POST | Trener klubu | Nowe wydarzenie; klub i autor z tokenu | Coach-only; schemat waliduje typy oraz daty. | `api/v1.py:324-334`; `schemas/v1.py` |
| `/api/v1/events/{event_id}` | GET | Członek klubu | Wydarzenie własnego klubu; ID z URL, klub z tokenu | Helper zwraca 404 dla obiektu spoza zakresu klubu. | `api/v1.py:338-343`; `services/scoping.py` |
| `/api/v1/events/{event_id}` | PATCH | Trener klubu | Wydarzenie własnego klubu; ID z URL, klub z tokenu | Coach-only i klubowy zakres obiektu. | `api/v1.py:346-359`; `services/scoping.py` |
| `/api/v1/events/{event_id}` | DELETE | Trener klubu | Wydarzenie własnego klubu; ID z URL, klub z tokenu | Coach-only i klubowy zakres obiektu. | `api/v1.py:362-369`; `services/scoping.py` |
| `/api/v1/events/{event_id}/availability` | PUT | Członek klubu | Własna obecność; `user_id` z tokenu, wydarzenie z URL | Zapis własnego statusu i szyfrowanego powodu; wydarzenie ograniczone do klubu. | `api/v1.py:373-395` |
| `/api/v1/events/{event_id}/availability/me` | GET | Członek klubu | Własna obecność; `user_id` z tokenu, wydarzenie z URL | Odczyt tylko własnego rekordu; powód odszyfrowywany dla właściciela. | `api/v1.py:399-415` |
| `/api/v1/events/{event_id}/availability/summary` | GET | Członek klubu | Podsumowanie obecności wydarzenia klubu; wydarzenie z URL | Zweryfikować, czy agregaty ujawniane zawodnikom są zgodne z polityką prywatności. | `api/v1.py:419-427` |
| `/api/v1/events/{event_id}/availability` | GET | Trener klubu | Obecności członków klubu dla wydarzenia; ID z URL | Coach-only; wrażliwe powody są osobnym endpointem raportu. | `api/v1.py:430-445` |
| `/api/v1/medical-reports` | GET | Trener klubu | Powody nieobecności członków klubu; klub z tokenu | Dane szczególnie wrażliwe; coach-only, ograniczone do klubu i audytowane. | `api/v1.py:448-481` |
| `/api/v1/medical-reports/{report_id}` | DELETE | Trener klubu | Raport medyczny własnego klubu; ID z URL, klub z tokenu | Coach-only, zapytanie ograniczone do klubu i audytowane. | `api/v1.py:483-503` |
| `/api/v1/tactics` | GET | Członek klubu | Taktyki własnego klubu; klub z tokenu | Zawodnik widzi tylko opublikowane; coach widzi wszystkie. | `api/v1.py:507-518` |
| `/api/v1/tactics/{tactic_id}` | GET | Członek klubu | Taktyka własnego klubu; ID z URL, klub z tokenu | Helper ogranicza odczyt do klubu i statusu publikacji. | `api/v1.py:521-525`; `services/scoping.py` |
| `/api/v1/club/invitations` | POST | Trener klubu | Nowe zaproszenie klubu; klub i twórca z tokenu | Token w odpowiedzi jest sekretem dostępu; sprawdzić limit tworzenia. | `api/v1.py:529-545` |
| `/api/v1/club/invitations` | GET | Trener klubu | Zaproszenia własnego klubu; klub z tokenu | Coach-only i filtr po klubie; odpowiedź bez surowych tokenów. | `api/v1.py:549-560` |
| `/api/v1/club/invitations/{invitation_id}` | DELETE | Trener klubu | Zaproszenie własnego klubu; ID z URL, klub z tokenu | Coach-only, obiekt wyszukiwany w zakresie klubu. | `api/v1.py:563-573` |
| `/api/v1/tactics` | POST | Trener klubu | Nowa taktyka klubu; klub i autor z tokenu | Coach-only; powiązane wydarzenie również sprawdzane w zakresie klubu. | `api/v1.py:578-592` |
| `/api/v1/tactics/{tactic_id}` | PUT | Trener klubu | Taktyka własnego klubu; ID z URL, klub z tokenu | Coach-only, sprawdzenie wersji oraz zakresu klubu. | `api/v1.py:596-611` |
| `/api/v1/tactics/{tactic_id}` | DELETE | Trener klubu | Taktyka własnego klubu; ID z URL, klub z tokenu | Coach-only i audyt operacji. | `api/v1.py:616-624` |
| `/api/v1/devices` | POST | Zalogowany użytkownik | Token urządzenia z body; właściciel ustawiany na `user.id` | Limit do 10 urządzeń na konto; ponowne użycie tokenu urządzenia przenosi jego właściciela. | `api/v1.py:629-652` |
| `/api/v1/invitations/preview` | POST | Każdy, z tokenem zaproszenia | Informacje o zaproszeniu wskazanym tokenem z body | Trasa publiczna; sprawdzić limitowanie i minimalizację odpowiedzi. | `api/v1.py:655-671` |

## 1.2 Macierz autoryzacji

### 1.2.1 Oczekiwane zachowanie dla każdego endpointu

`A` oznacza użytkownika należącego do klubu A; w przypadku endpointu
trenera konto A musi mieć rolę trenera. `B` oznacza obiekt należący do innego
klubu. `—` oznacza, że scenariusz nie dotyczy danego endpointu. Testy z kontami
A/B na działającym API pozostają do wykonania.

| Endpoint | Bez tokenu | Token A, własny zakres | Token A, obiekt klubu B | Zawodnik → funkcja trenera |
|---|---|---|---|---|
| `GET /api/health` | 200 | — | — | — |
| `POST /api/auth/login` | 200 przy poprawnych danych; inaczej 401 | — | — | — |
| `POST /api/auth/register` | 201 przy poprawnym body | — | — | — |
| `GET /api/auth/me` | 401 | 200, profil A | — | — |
| `PATCH /api/auth/me` | 401 | 200, zmienia profil A | — | — |
| `GET /api/profile/photo` | 401 | 200, zdjęcie A lub brak zdjęcia | — | — |
| `PUT /api/profile/photo` | 401 | 200, zapisuje zdjęcie A | — | — |
| `POST /api/auth/refresh` | 401 z niepoprawnym refresh tokenem; brak body daje 422 | 200 z refresh tokenem A | — | — |
| `POST /api/auth/logout` | Bez Bearer: 204 z poprawnym refresh tokenem w body; nieznany token niczego nie unieważnia | 204 dla sesji A | — | — |
| `POST /api/auth/password` | 401 | 204, zmienia hasło A | — | — |
| `GET /api/events` | 401 | 200, wydarzenia klubu A | Nie zwraca danych klubu B | — |
| `POST /api/events` | 401 | 201 dla trenera A | — | 403 |
| `POST /api/events/{event_id}/attendance` | 401 | 200, zapis obecności A | 404 dla wydarzenia B | — |
| `GET /api/tactics` | 401 | 200, taktyki klubu A | Nie zwraca danych klubu B | — |
| `POST /api/tactics` | 401 | 201 dla trenera A | — | 403 |
| `PUT /api/tactics/{tactic_id}` | 401 | 200 dla trenera A | 404 dla taktyki B | 403 |
| `DELETE /api/tactics/{tactic_id}` | 401 | 204 dla trenera A | 404 dla taktyki B | 403 |
| `GET /api/team/members` | 401 | 200, członkowie klubu A | Nie zwraca danych klubu B | — |
| `DELETE /api/team/members/{member_id}` | 401 | 204 dla trenera A | 404 dla członka B | 403 |
| `GET /api/invitations` | 401 | 200 dla trenera A | Nie zwraca zaproszeń klubu B | 403 |
| `DELETE /api/invitations/{invitation_id}` | 401 | 204 dla trenera A | 404 dla zaproszenia B | 403 |
| `GET /api/medical-reports` | 401 | 200 dla trenera A | Nie zwraca raportów klubu B | 403 |
| `POST /api/medical-reports` | 401 | 201 dla trenera A, jeśli gracz jest w klubie A | 404 dla gracza B | 403 |
| `DELETE /api/medical-reports/{report_id}` | 401 | 204 dla trenera A | 404 dla raportu B | 403 |
| `POST /api/invitations` | 401 | 201 dla trenera A | — | 403 |
| `POST /api/devices` | 401 | 204, token urządzenia przypisany do A | — | — |
| `DELETE /api/devices/{token}` | 401 | 204; usuwa tylko urządzenie A | 204 bez ujawnienia, jeśli token należy do B | — |
| `GET /api/v1/health` | 200 | — | — | — |
| `POST /api/v1/auth/register-coach` | 201 przy poprawnym body | — | — | — |
| `POST /api/v1/auth/register-player` | 201 przy poprawnym body i zaproszeniu | — | — | — |
| `POST /api/v1/auth/login` | 200 przy poprawnych danych; inaczej 401 | — | — | — |
| `POST /api/v1/auth/refresh` | 401 z niepoprawnym refresh tokenem; brak body daje 422 | 200 z refresh tokenem A | — | — |
| `POST /api/v1/auth/logout` | Bez Bearer: 204 z poprawnym refresh tokenem w body; nieznany token niczego nie unieważnia | 204 dla sesji A | — | — |
| `POST /api/v1/auth/logout-all` | 401 | 204, unieważnia sesje A | — | — |
| `POST /api/v1/auth/change-password` | 401 | 200, zmienia hasło A | — | — |
| `GET /api/v1/users/me` | 401 | 200, profil A | — | — |
| `PATCH /api/v1/users/me` | 401 | 200, zmienia profil A | — | — |
| `GET /api/v1/club` | 401 | 200, klub A | Nie zwraca danych klubu B | — |
| `PATCH /api/v1/club` | 401 | 200 dla trenera A | — | 403 |
| `GET /api/v1/club/members` | 401 | 200, członkowie klubu A | Nie zwraca danych klubu B | — |
| `GET /api/v1/events` | 401 | 200, wydarzenia klubu A | Nie zwraca danych klubu B | — |
| `POST /api/v1/events` | 401 | 201 dla trenera A | — | 403 |
| `GET /api/v1/events/{event_id}` | 401 | 200 dla wydarzenia A | 404 dla wydarzenia B | — |
| `PATCH /api/v1/events/{event_id}` | 401 | 200 dla trenera A | 404 dla wydarzenia B | 403 |
| `DELETE /api/v1/events/{event_id}` | 401 | 204 dla trenera A | 404 dla wydarzenia B | 403 |
| `PUT /api/v1/events/{event_id}/availability` | 401 | 200, zapisuje obecność A | 404 dla wydarzenia B | — |
| `GET /api/v1/events/{event_id}/availability/me` | 401 | 200, tylko obecność A | 404 dla wydarzenia B | — |
| `GET /api/v1/events/{event_id}/availability/summary` | 401 | 200, agregat wydarzenia A | 404 dla wydarzenia B | — |
| `GET /api/v1/events/{event_id}/availability` | 401 | 200 dla trenera A | 404 dla wydarzenia B | 403 |
| `GET /api/v1/medical-reports` | 401 | 200 dla trenera A | Nie zwraca danych klubu B | 403 |
| `DELETE /api/v1/medical-reports/{report_id}` | 401 | 204 dla trenera A | 404 dla raportu B | 403 |
| `GET /api/v1/tactics` | 401 | 200, taktyki klubu A | Nie zwraca danych klubu B | — |
| `GET /api/v1/tactics/{tactic_id}` | 401 | 200 dla taktyki A | 404 dla taktyki B | — |
| `POST /api/v1/club/invitations` | 401 | 201 dla trenera A | — | 403 |
| `GET /api/v1/club/invitations` | 401 | 200 dla trenera A | Nie zwraca zaproszeń klubu B | 403 |
| `DELETE /api/v1/club/invitations/{invitation_id}` | 401 | 204 dla trenera A | 404 dla zaproszenia B | 403 |
| `POST /api/v1/tactics` | 401 | 201 dla trenera A | — | 403 |
| `PUT /api/v1/tactics/{tactic_id}` | 401 | 200 dla trenera A | 404 dla taktyki B | 403 |
| `DELETE /api/v1/tactics/{tactic_id}` | 401 | 204 dla trenera A | 404 dla taktyki B | 403 |
| `POST /api/v1/devices` | 401 | 201, token urządzenia przypisany do A | — | — |
| `POST /api/v1/invitations/preview` | 200 przy poprawnym tokenie zaproszenia | — | — | — |

### 1.2.2 Scenariusze do sprawdzenia

Poniższe scenariusze uzupełniają macierz endpointów. To ocena kodu, nie wyniki
żądań wykonanych na działającym API. Dowody z kont A i B, żądania i odpowiedzi
pozostają do zebrania.

- **Brak tokenu lub token zmieniony:** Chroniona trasa powinna odrzucić
  żądanie (`401`). `get_current_user` odrzuca brakujące i niepoprawne tokeny;
  sprawdzenie live pozostaje do wykonania. Sprawdzić przez Bruno/Postman lub
  `curl -i`; dowód w `backend/app/api/deps.py:14-34`.
- **Token A, obiekt klubu B:** Użytkownik A nie powinien uzyskać dostępu;
  obiekt obcego klubu powinien być ukryty (`404`). Trasy wydarzeń, taktyk,
  zaproszeń i raportów filtrują po `club_id`, ale testu z dwoma klubami nie
  znaleziono. Sprawdzić w Bruno; `backend/app/services/scoping.py` i
  `backend/app/api/v1.py`.
- **Dodatkowe pole `role` w zapisie:** Rola nie może być zmieniona przez
  zawodnika. `/api/v1/users/me` odrzuca nadmiarowe pola i aktualizuje tylko
  `full_name`; w starszej trasie `/api/auth/me` DTO również ogranicza
  aktualizowane pola. Test z `PATCH` zawierającym `role` pozostaje do
  wykonania; `backend/app/api/v1.py:257-264`,
  `backend/app/schemas/v1.py:15-22,53-55`, `backend/app/main.py:194-205`.
- **Zbędne pola w odpowiedzi:** Odpowiedź nie powinna ujawniać hashy haseł ani
  danych niepotrzebnych do funkcji. `UserMe` nie zawiera hasha. Starsze
  `/api/team/members` zwraca e-maile również zawodnikom, w przeciwieństwie do
  wersji v1, która ogranicza je do trenerów. Porównać odpowiedzi
  `GET /users/me` i list członków; `backend/app/schemas/v1.py:15-23`,
  `backend/app/api/v1.py:295-308`, `backend/app/main.py:381-386`.
- **Zawodnik wywołuje funkcję trenera:** Serwer powinien zwrócić `403`.
  `require_coach` weryfikuje rolę po stronie backendu; istniejący test
  zawodnika dla `/api/medical-reports` oczekuje 403, pozostałe funkcje wymagają
  testów. Uruchomić testy API i sprawdzić endpointy dostępne tylko trenerowi;
  `backend/app/api/deps.py:36-40`, `backend/tests/test_api.py:120-128`.
- **100 logowań w minutę:** Ochrona powinna ograniczać próby masowego
  logowania. `/api/auth/login` ma limit 10/min/IP, natomiast dla
  `/api/v1/auth/login` nie widać analogicznego limitera. Powtórzyć żądania do
  obu tras; `backend/app/main.py:121-123`, `backend/app/api/v1.py:128-160`.
- **Błędne dane i treść błędu:** Odpowiedź nie powinna ujawniać stack trace,
  SQL ani sekretów. Kod zwraca ogólne kody typowych błędów logowania i
  autoryzacji; odpowiedzi live nie sprawdzono. Wysłać błędne dane przez
  `curl -i`; `backend/app/main.py`, `backend/app/api/v1.py`,
  `backend/app/api/deps.py`.
- **Swagger, starsze wersje i trasy testowe:** Inwentarz powinien obejmować
  wszystkie wystawione wersje; dostęp do dokumentacji produkcyjnej trzeba
  ustalić. Aplikacja montuje `/api` i `/api/v1`, a wyłączenia Swagger/OpenAPI
  nie widać przy inicjalizacji. Sprawdzić `/openapi.json`, `/docs` oraz
  konfigurację wdrożenia; `backend/app/main.py:110-113,489-491`.
- **Sekrety w repozytorium i paczce:** Sekrety nie powinny trafiać do
  repozytorium ani artefaktów. README wskazuje lokalny `.env`; skanu Gitleaks
  ani paczki aplikacji nie wykonano. Sprawdzić Gitleaks i artefakt;
  `backend/README.md` (konfiguracja `.env` i sekretów).
- **Bezpośredni dostęp do BaaS:** Reguły BaaS muszą chronić dane także przy
  pominięciu aplikacji. Nie znaleziono bezpośrednich kolekcji Firebase ani
  tabel Supabase; tokeny FCM są obsługiwane przez backend. Potwierdzić
  przeglądem klienta i konfiguracji usług;
  `backend/app/main.py:464-477`, `backend/app/api/v1.py:629-652`.

## 1.3 Decyzje

| # | Decyzja | Dowód / źródło | Status |
|---|---|---|---|
| 1 | Ujednolicić limitowanie prób logowania na `/api/auth/login` i `/api/v1/auth/login`; dodać test limitu. | Obie trasy mają limit 10/min; zablokowane konto zwraca to samo `401 invalid_credentials` co nieznane konto. Test: `backend/tests/test_authz_matrix.py` (`test_login_is_rate_limited`, `test_locked_account_is_indistinguishable_from_unknown_account`). Źródło: OWASP API Security Top 10, API4. | Wdrożone, przetestowane |
| 2 | Potwierdzić, czy publiczna rejestracja trenera i tworzenie nowych klubów są zamierzone; jeśli nie, ograniczyć tę funkcję zaproszeniem lub kontrolowanym procesem. | `POST /api/v1/auth/register-coach` tworzy klub oraz konto z rolą trenera (`backend/app/api/v1.py:68-88`). Źródło: OWASP API Security Top 10, API5/API6. | Decyzja produktowa |
| 3 | Dodać testy autoryzacji z dwoma klubami dla identyfikatorów obiektów we wszystkich wersjach API oraz testy `401`/`403` bezpośrednio na trasach chronionych. | Widoczne są filtry klubowe i test zawodnika dla raportów medycznych; macierz dwóch klubów (404 dla obiektów klubu B na trasach `/api` i `/api/v1`), 403 dla zawodnika na funkcjach trenera, 401 bez tokenu / z podrobionym tokenem, mass assignment roli → 422. Test: `backend/tests/test_authz_matrix.py`. Źródło: OWASP API Security Top 10, API1/API3/API5. | Przetestowane — brak luk |
| 4 | Rozstrzygnąć dostęp do e-maili w `/api/team/members`; zachować zasadę minimalizacji danych, jeśli zawodnicy nie potrzebują e-maili innych członków. | Obie wersje zwracają e-mail tylko coachowi (klient Flutter nie używa tego pola). Test: `test_responses_do_not_leak_extra_fields`. Źródło: OWASP API Security Top 10, API3. | Wdrożone, przetestowane |
| 5 | Ustalić politykę produkcyjną dla Swagger/OpenAPI oraz utrzymania starszych tras `/api`; ograniczyć dostęp do dokumentacji, jeśli nie jest potrzebna publicznie. | Aplikacja montuje `/api` i `/api/v1`; przy `ENV=prod` `docs_url`, `redoc_url` i `openapi_url` są wyłączone (`backend/app/main.py`). Test: `test_swagger_is_disabled_in_production`. Utrzymanie tras `/api` — nadal decyzja (używa ich klient). Źródło: OWASP API Security Top 10, API9/API8. | Swagger: wdrożone; trasy `/api`: do decyzji |
| 6 | Dodać ograniczenie częstotliwości dla podglądu zaproszeń i tworzenia zaproszeń oraz zweryfikować granice paginacji we wszystkich listach v1. | `/api/v1/invitations/preview` nie ma widocznego limitera; trasy wydarzeń i taktyk przyjmują `limit`/`offset` bez jawnych granic, w odróżnieniu od członków klubu (`backend/app/api/v1.py:295-321,507-518,655-671`). Wdrożono: limit 20/min na podgląd zaproszeń, 5/min na rejestrację (`/api/auth/register`, `register-coach`, `register-player`), granice paginacji we wszystkich listach v1 (`test_pagination_is_bounded`). Tworzenie zaproszeń jest coach-only i nie ma osobnego limitu. Źródło: OWASP API Security Top 10, API4/API6. | Wdrożone, przetestowane |
| 7 | Wykonać skan sekretów i sprawdzić odpowiedzi błędów oraz dokumentacji na wdrożonym środowisku; zapisać wyniki jako dowody testów. | Raport nie zawiera wyników Gitleaks ani żądań live; instrukcja backendu wskazuje używanie lokalnego `.env` (`backend/README.md`). Źródło: OWASP API Security Top 10, API8. | Nie wykonano w tym raporcie |
