#import "szablon.typ": zastosuj-styl, strona-tytulowa
#show: zastosuj-styl

#strona-tytulowa(
  [Konrad Maślanka 69988, Marcin Rzepka 69841],
  [Badanie wydajności, dostępności i jakości technicznej serwisu Centrum Studiów Podyplomowych WSIiZ],
  [dr inż. Leszek Puzio],
  [Rzeszów 2026],
)

// ==================== SPIS TREŚCI ====================
#pagebreak()
#set page(
  paper: "a4",
  margin: (top: 2.3cm, bottom: 2.3cm, left: 2.5cm, right: 2.5cm),
  numbering: "1",
  footer: context align(center)[#text(size: 9.5pt, fill: black)[#counter(page).display()]],
)
#counter(page).update(1)

#outline(title: text(size: 15pt, weight: "bold")[Spis treści], indent: 1.5em, depth: 2)

#pagebreak()

// ==================== 1. WSTĘP ====================
= Wstęp

Niniejsze opracowanie dokumentuje projekt zaliczeniowy z przedmiotu *Testowanie i jakość oprogramowania*, zrealizowany na kierunku Informatyka (specjalność Technologie internetowe i mobilne) w Wyższej Szkole Informatyki i Zarządzania w Rzeszowie. Jako obiekt badań wybraliśmy oficjalny serwis ofertowy *Centrum Studiów Podyplomowych WSIiZ* działający pod adresem `https://podyplomowe.wsiz.edu.pl/`.

Głównym celem pracy była praktyczna ocena jakości technicznej działającej aplikacji webowej w czterech obszarach: poprawności podstawowych funkcji użytkownika, dostępności cyfrowej i bezpieczeństwa nagłówków HTTP, czasu odpowiedzi serwera oraz szybkości renderowania po stronie przeglądarki (Core Web Vitals). Na podstawie zebranych danych wskazaliśmy konkretne przyczyny spowolnień i uchybień oraz opracowaliśmy priorytetową listę działań naprawczych możliwych do wdrożenia przez zespół administracyjny uczelni.

Wszystkie pomiary przeprowadziliśmy w sposób nieinwazyjny. Świadomie zrezygnowaliśmy z testów obciążeniowych i przeciążeniowych oraz z wysyłania formularzy rekrutacyjnych lub kontaktowych, aby nie zakłócać pracy produkcyjnego serwera uczelni. W teście czasu odpowiedzi serwera żądania HTTPS wysyłaliśmy pojedynczo z półtorasekundowym odstępem między kolejnymi próbami.

// ==================== 2. PRZEDMIOT BADAŃ ====================
= Przedmiot badań i środowisko pomiarowe

== Charakterystyka serwisu Centrum Studiów Podyplomowych

Portal CSP WSIiZ pełni rolę informacyjnego i ofertowego katalogu studiów podyplomowych oraz szkoleń. Użytkownicy korzystają z niego głównie w trybie odczytu: przeglądają stronę główną, filtrują katalog kierunków według kategorii i formy studiów, czytają opisy programów zajęć, sprawdzają sylwetki wykładowców oraz przeglądają aktualności i zasady rekrutacji.

Inspekcja nagłówków HTTP, dokumentów HTML oraz zapisanych archiwów HAR pozwoliła określić architekturę techniczną serwisu. Witryna działa na serwerze *Apache* z pełną obsługą protokołu *HTTP/2* dla zasobów własnych i kompresją `gzip`. Warstwa aplikacji opiera się na systemie *WordPress* z motywem potomnym `oceanwp-child` oraz wtyczką *Toolset* (Views / Blocks) odpowiedzialną za dynamiczne filtrowanie listy kierunków przez AJAX. Za buforowanie stron odpowiada *WP Rocket* (w stopce HTML buforowanych dokumentów pojawia się znacznik `Debug: cached@`), a na stronach ładują się ponadto usługi zewnętrzne: system zgód *Cookiebot*, *Google Tag Manager* (`GTM-TBX4Q5M`), *Google Analytics 4*, skrypty reklamowe Google Ads oraz czcionki *Google Fonts* pobierane po protokole HTTP/3.

== Zakres i plan badań

Aby nie ograniczać oceny wyłącznie do strony głównej, objęliśmy pomiarami siedem różnych szablonów portalu: stronę główną (`/`), katalog kierunków A-Z (`/studia-podyplomowe-lista-a-z/`), dział tematyczny Informatyka (`/kategoria-studiow/informatyka/`), kartę pojedynczego kierunku (`/studia-podyplomowe/cyberbezpieczenstwo-systemow-informatycznych/`), wykaz kadry (`/kadra-trenerzy/`), listę aktualności (`/aktualnosci/`) oraz stronę rekrutacji (`/rekrutacja/`). W badaniu czasu odpowiedzi serwera uwzględniliśmy dodatkowo dwa dynamiczne adresy: wyszukiwarkę (`/?s=informatyka`) oraz punkt końcowy REST API (`/wp-json/wp/v2/posts?per_page=5`).

Prace podzieliliśmy na sześć niezależnych modułów badawczych, których zakres i progi oceny zebraliśmy w tabeli 1.

#figure(
  kind: table,
  caption: [Plan badań i przyjęte kryteria oceny],
  table(
    columns: (24%, 44%, 32%),
    align: (left, left, left),
    [*Obszar badania*], [*Zakres i liczba pomiarów*], [*Przyjęte kryterium*],
    [Testy funkcjonalne E2E], [6 przypadków (`TF-1` do `TF-6`) w przeglądarce headless oraz 10 sesji interakcji (INP)], [poprawne działanie funkcji; INP <= 200 ms],
    [Dostępność i SEO], [audyt 7 podstron w profilu komputerowym (WCAG 2.1, dobre praktyki, SEO)], [wynik >= 90 pkt w każdej kategorii],
    [Czas odpowiedzi serwera], [160 pojedynczych żądań HTTPS (10 z cache, 10 bez cache na podstronę + 2 adresy dynamiczne)], [TTFB <= 600 ms (krytyczny > 1000 ms)],
    [Core Web Vitals], [56 kombinacji (7 podstron x 8 scenariuszy) po 3 serie, łącznie 168 raportów Lighthouse], [LCP <= 2,5 s; FCP <= 1,8 s; TBT <= 200 ms; CLS <= 0,10; Score >= 90],
    [Ruch sieciowy i DOM], [7 archiwów HAR po przewinięciu strony, protokoły, obrazy, nagłówki ochronne, węzły DOM], [limit <= 1500 węzłów DOM; formaty WebP/AVIF; komplet nagłówków],
    [Weryfikacja SLA], [automatyczne sprawdzenie 196 reguł na podstawie zebranych median], [brak błędów krytycznych (`FAIL`)],
  )
) <tab:plan>

== Autorskie narzędzie pomiarowe i stanowisko testowe

Na potrzeby projektu przygotowaliśmy własny pakiet skryptów w Node.js (moduły ES) sterowany wspólnym interfejsem wiersza poleceń `src/cli.js`. Konfigurację podstron, scenariuszy i progów oceny wydzieliliśmy do pliku `src/settings.js`, a poszczególne typy badań umieściliśmy w sześciu osobnych modułach katalogu `src/suites/` (rysunek 1).

#figure(
  kind: image,
  caption: [Przepływ danych w przygotowanym pakiecie pomiarowym],
  image("wykresy/schemat_narzedzia.svg", width: 99%),
) <rys:schemat>

Wszystkie pomiary, zestawienia liczbowe i wykresy prezentowane w dalszej części pracy pochodzą z badań własnych przeprowadzonych 19 grudnia 2026 r. na jednym komputerze z systemem Windows 11 (`win32 10.0.26200`), w środowisku Node.js `v26.13.0`, z wykorzystaniem przeglądarki Microsoft Edge 159 w trybie `headless=new` (silnik Chromium) oraz narzędzi Lighthouse `12.8.2` i `puppeteer-core`. Zmierzone obciążenie maszyny pomiarowej odpowiadało wskaźnikowi `BenchmarkIndex = 5532,0`. Wykresy wykonaliśmy w Pythonie (`matplotlib`) jako grafikę wektorową SVG. Kod źródłowy narzędzia, surowe wyniki w formatach JSON/CSV/HAR oraz źródło niniejszego raportu udostępniliśmy w publicznym repozytorium `https://github.com/KonradButtermilk/podyplomowe-wsiz-perf-tests`.

// ==================== 3. FUNKCJONALNOŚĆ, WCAG I BEZPIECZEŃSTWO ====================
= Weryfikacja funkcjonalna, dostępność cyfrowa i bezpieczeństwo HTTP

== Wyniki testów funkcjonalnych E2E oraz interaktywność

Ocenę serwisu rozpoczęliśmy od sprawdzenia, czy podstawowe elementy nawigacji i interakcji działają poprawnie z perspektywy użytkownika. Przy użyciu modułu `functional-e2e.js` uruchomiliśmy sześć automatycznych przypadków testowych (`TF-1` do `TF-6`) na żywym portalu (tabela 2).

#figure(
  kind: table,
  caption: [Wyniki automatycznych testów funkcjonalnych i kontrolnych],
  table(
    columns: (9%, 29%, 10%, 11%, 41%),
    align: (left, left, center, right, left),
    [*Kod*], [*Przypadek testowy*], [*Wynik*], [*Czas*], [*Zaobserwowane zachowanie*],
    [`TF-1`], [Menu mobilne (Mega Menu)], [*FAIL*], [1141 ms], [`aria-expanded`: `false` -> `false` po kliknięciu],
    [`TF-2`], [Filtr AJAX katalogu A-Z], [PASS], [3505 ms], [Kategoria „Informatyka”: liczba linków 47 -> 13],
    [`TF-3`], [Wyszukiwarka `/?s=informatyka`], [PASS], [1411 ms], [HTTP 200, 88 pasujących elementów na stronie],
    [`TF-4`], [Akordeon programu studiów], [PASS], [2034 ms], [Sekcja `#container_program`: 0 px -> 4207 px],
    [`TF-5`], [Ładowanie obrazów (brak 404)], [*FAIL*], [1263 ms], [3 obrazy zwracają HTTP 404 (podwojona domena)],
    [`TF-6`], [Nagłówki bezpieczeństwa HTTP], [*FAIL*], [388 ms], [Brak 4/4 badanych nagłówków ochronnych],
  )
) <tab:e2e>

Połowa przypadków testowych zakończyła się wynikiem pozytywnym. Filtrowanie katalogu kierunków (`TF-2`) bez przeładowania strony poprawnie ograniczyło listę odnośników z 47 do 13 dla wybranej kategorii „Informatyka”. Wyszukiwarka (`TF-3`) zwróciła poprawną stronę wyników z 88 pasującymi elementami, a przycisk na karcie kierunku (`TF-4`) rozwinął ukrytą sekcję programu zajęć do pełnej wysokości 4207 px.

Nie powiódł się test `TF-1`: na ekranie mobilnym `412x823 px` pierwsze kliknięcie przycisku otwierającego menu nie zmieniło atrybutu `aria-expanded`. W codziennym użyciu może to oznaczać konieczność ponownego dotknięcia ikony lub chwilową przeszkodę w postaci okna zgód ładowanego nad treścią.

W osobnych dziesięciu scenariuszach interakcji *User Flows* (5 dla smartfona LTE i 5 dla komputera `1350x940 px`) zbadaliśmy opóźnienie reakcji na działania użytkownika (*INP*). We wszystkich sesjach zawierających kliknięcie zmierzona wartość pozostała na bardzo niskim poziomie: *17,0 ms* na stronie głównej (smartfon LTE), *33,8 ms* podczas rozwijania programu kierunku (smartfon LTE) oraz *35,7 ms* w analogicznym teście na komputerze. Czas blokowania wątku głównego podczas interakcji nie przekroczył *2 ms*. Oznacza to, że po załadowaniu dokumentu interfejs reaguje sprawnie i bez odczuwalnych przycięć.

== Błędne odwołania HTTP 404, `wp-cron` oraz nagłówki ochronne

Test `TF-5` wykrył powtarzalny błąd konfiguracyjny obecny na *każdej z siedmiu badanych podstron*. W kodzie szablonu trzy adresy plików graficznych zostały wpisane bez schematu `https://`, przez co przeglądarka traktuje nazwę domeny jak katalog względny i wysyła żądania pod nieistniejące ścieżki:

- `.../podyplomowe.wsiz.edu.pl/wp-content/uploads/2023/11/Vector.png` (HTTP 404, ok. 85 KB),
- `.../podyplomowe.wsiz.edu.pl/wp-content/uploads/2023/11/Vector1.png` (HTTP 404, ok. 85 KB),
- `.../podyplomowe.wsiz.edu.pl/wp-content/uploads/2023/11/Instagram_Glyph_White-1.png` (HTTP 404, ok. 85 KB).

Zamiast lekkich ikon serwer odsyła pełne strony błędu HTML o łącznej wadze około *250 KB na każdej odsłonie*. Co więcej, w jednym z tych błędnych żądań pojawił się parametr `?doing_wp_cron=...`, co oznacza, że harmonogram zadań WordPressa uruchamia się synchronicznie podczas zwykłych odwiedzin użytkowników zamiast działać jako zadanie systemowe po stronie serwera.

Równie istotnym uchybieniem jest wynik testu `TF-6`. Serwer nie zwraca czterech podstawowych nagłówków bezpieczeństwa: `Strict-Transport-Security` (HSTS), `X-Content-Type-Options`, `X-Frame-Options` oraz `Content-Security-Policy`. Dodatkowa inspekcja przeprowadzona w module `network-inspector.js` potwierdziła ponadto brak nagłówków `Referrer-Policy` i `Permissions-Policy`. Ich włączenie nie wymaga ingerencji w treść stron i stanowi prosty sposób ograniczenia ryzyka ataków typu clickjacking czy MIME sniffing.

== Dostępność cyfrowa WCAG 2.1, dobre praktyki i SEO

Zestawienie ocen jakościowych uzyskanych w profilu komputerowym Lighthouse dla wszystkich siedmiu podstron przedstawia rysunek 2. Średnia ocen wyniosła *85,9 pkt* dla dostępności cyfrowej (WCAG), *96,0 pkt* dla dobrych praktyk oraz *88,0 pkt* dla SEO.

#figure(
  kind: image,
  caption: [Oceny dostępności WCAG, dobrych praktyk, SEO oraz wydajności na tle progu 90 pkt],
  image("wykresy/oceny_jakosci.svg", width: 97%),
) <rys:jakosc>

W przypadku dostępności żadna podstrona nie osiągnęła progu 90 pkt (wyniki od 83 do 89 pkt). Powtarzające się uwagi dotyczą braku atrybutów `alt` przy części obrazów, obecności przycisków i linków ikonowych bez czytelnej nazwy dla czytników ekranu, niewystarczającego kontrastu wybranych napisów oraz nieprawidłowego użycia ról ARIA. W kategorii *Dobre praktyki* (96 pkt na każdej podstronie) punkty odejmowane są głównie za błędy rejestrowane w konsoli przeglądarki, wywoływane przez wspomniane wyżej żądania HTTP 404. W zakresie SEO najwyżej oceniono stronę główną, katalog kierunków oraz rekrutację (po 92 pkt), natomiast pozostałe cztery podstrony uzyskały po 85 pkt, przede wszystkim ze względu na brakujące opisy alternatywne grafik.

// ==================== 4. WYDAJNOŚĆ ====================
= Badania wydajnościowe warstwy serwerowej i klienckiej

== Czas odpowiedzi serwera i skuteczność WP Rocket

Badanie czasu do otrzymania pierwszego bajtu odpowiedzi (TTFB) przeprowadziliśmy modułem `backend-probe.js`, wysyłając po 10 pojedynczych żądań HTTPS dla zwykłego adresu oraz dla adresu z parametrem `?nocache=<znacznik>`, który wymusza ominięcie pamięci podręcznej WP Rocket (rysunek 3). Czas obejmował pełne zestawienie połączenia (DNS, TCP, TLS) aż do odbioru pierwszych nagłówków.

#figure(
  kind: image,
  caption: [Mediana TTFB (skala logarytmiczna) oraz krotność spowolnienia po ominięciu pamięci WP Rocket],
  image("wykresy/ttfb_serwer.svg", width: 99%),
) <rys:ttfb>

Sześć z siedmiu podstron korzysta z pamięci podręcznej WP Rocket (10 na 10 trafień) i odpowiada w bardzo krótkim czasie: mediana TTFB wynosi od *43,0 ms* (rekrutacja) do *50,7 ms* (wykaz kadry), przy 95. percentylu nieprzekraczającym *64,4 ms*. Jedynym wyjątkiem jest podstrona *Aktualności*, gdzie żadne z dziesięciu żądań nie zostało obsłużone z cache (`0/10`). Jej mediana TTFB wynosi *674,7 ms* (95. percentyl: 808,5 ms), co oznacza przekroczenie przyjętego progu 600 ms przy każdej wizycie.

Po wymuszonym ominięciu pamięci podręcznej każda badana podstrona przekracza próg 600 ms. Na pięciu standardowych widokach czas odpowiedzi wydłuża się od *14,4 razy* (rekrutacja: 617,5 ms) do *21,5 razy* (katalog kierunków: 990,1 ms). Wyszukiwarka (`/?s=informatyka`) odpowiadała w *677,5 ms* (mediana), a REST API w *616,6 ms*.

Najbardziej wrażliwa na brak buforowania jest strona *Kadra i trenerzy*: po ominięciu WP Rocket mediana TTFB rośnie aż *74,8-krotnie*, z *50,7 ms* do *3794,0 ms* (95. percentyl: *4746,8 ms*). Podczas serii bez cache oraz na niebuforowanych Aktualnościach pojawiały się też sporadyczne przekierowania HTTP 302 trwające ok. 460 do 614 ms. Pokazuje to, że po każdym czyszczeniu cache lub zmianie treści pierwszy odwiedzający stronę kadry musi czekać na dokument niemal cztery sekundy.

== Czasy ładowania Core Web Vitals

Pełny obraz wyników uzyskanych w 56 wariantach pomiarowych Lighthouse (7 podstron x 8 scenariuszy) przedstawia mapa ciepła na rysunku 4.

#figure(
  kind: image,
  caption: [Mapa ciepła mediany LCP oraz oceny Lighthouse we wszystkich 56 wariantach pomiarowych],
  image("wykresy/mapa_ciepla_lcp.svg", width: 99%),
) <rys:mapa>

Na urządzeniach mobilnych w scenariuszu *Smartfon LTE* żadna z badanych podstron nie spełnia progu dobrego LCP (2,5 s) ani oceny 90 pkt. Mediany LCP mieszczą się między *4,23 s* (opis kierunku) a *11,04 s* (katalog kierunków), a oceny ogólne wynoszą od *63 do 75 pkt*. W wolniejszym scenariuszu *Smartfon 3G* czas LCP rośnie do *9,77 do 25,08 s*. Dla kontrastu na komputerze (*Komputer 10 Mb/s*) cztery podstrony osiągają bardzo dobre wyniki *93 do 95 pkt* (LCP poniżej 1,5 s), a w scenariuszu *Komputer (pełne łącze)* sześć z siedmiu podstron zamyka się w przedziale *99 do 100 pkt*. Jedynym wyjątkiem pozostają niebuforowane *Aktualności* z oceną *74 pkt* i LCP *3,96 s* nawet na szybkim łączu bez ograniczeń.

Aby łatwo porównać zachowanie wszystkich podstron w jednym miejscu, w tabeli 3 zebraliśmy przekrojowe wskaźniki z różnych warstw badania: serwerowej, renderowania, zasobów oraz złożoności dokumentu.

#figure(
  kind: table,
  caption: [Zbiorcze porównanie kluczowych wskaźników badanych podstron],
  table(
    columns: (23%, 12%, 12%, 12%, 13%, 14%, 14%),
    align: (left, right, right, right, right, right, right),
    [*Podstrona*], [*TTFB dom. [ms]*], [*LCP LTE [s]*], [*LCP PC [s]*], [*Transfer LTE [KB]*], [*Węzły DOM*], [*Za duże obrazy*],
    [Strona główna], [46,2], [6,79], [1,46], [1974], [1299], [8],
    [Katalog kierunków A-Z], [46,1], [11,04], [1,44], [1610], [1513], [27],
    [Dział Informatyka], [44,0], [4,75], [1,42], [1573], [1100], [13],
    [Opis kierunku], [49,8], [4,23], [1,49], [1881], [1548], [3],
    [Kadra i trenerzy], [50,7], [10,91], [2,66], [2918], [4128], [0],
    [Aktualności], [674,7], [10,86], [2,95], [1842], [975], [2],
    [Rekrutacja], [43,0], [10,01], [2,14], [2671], [973], [0],
  )
) <tab:zbiorcza>

Czas blokowania wątku głównego (*TBT*) okazał się niski na wszystkich podstronach (*0 ms* na komputerze oraz *3 do 65 ms* na smartfonie LTE). Stabilność wizualna (*CLS*) w profilach bazowych mieści się w normie (<= 0,07), choć w pojedynczej serii pomiarowej na stronie głównej (komputer) sięgnęła 0,109, a w scenariuszu powrotu na opisie kierunku (smartfon LTE) wyniosła 0,114. W bilansie automatycznych kontroli SLA (`node src/cli.js sla`) spośród *196 reguł* dokładnie *95* zakończyło się wynikiem pozytywnym (`PASS`), *78* ostrzeżeniem (`WARN`), a *23* przekroczeniem krytycznym (`FAIL`). Wszystkie przekroczenia krytyczne dotyczyły wyłącznie scenariusza *Smartfon LTE*.

== Przyczyny opóźnień LCP, brak WebP/AVIF i złożoność DOM

Rozbicie czasu LCP na cztery fazy w scenariuszu *Smartfon LTE* (rysunek 5, panel A) ujawnia dwa zupełnie odmienne mechanizmy spowalniające pierwsze wyświetlenie treści. Na stronach *Kadra i trenerzy* (`div.full-bg.header_teachers`), *Rekrutacja* (`div.full-bg`) oraz *Strona główna* (zdjęcie główne w sekcji otwierającej) wąskim gardłem są ciężkie obrazy PNG/JPEG w górnej części ekranu. Według audytu Lighthouse sama konwersja do formatu WebP lub AVIF pozwoliłaby zaoszczędzić *1280 KB* na stronie kadry oraz *1124 KB* na stronie rekrutacji.

Z kolei na *Katalogu kierunków A-Z* oraz *Aktualnościach* największym wyrenderowanym elementem okazuje się blok tekstowy banera zgód *Cookiebot* (`#CybotCookiebotDialogBodyContentText`). Ponieważ skrypt ten uruchamia się dopiero po wstępnym załadowaniu strony, niemal cały czas LCP (*9,75 do 10,42 s*) przypada na fazę opóźnienia renderowania.

#figure(
  kind: image,
  caption: [Rozkład czterech faz LCP (panel A) oraz transfer sieciowy zależnie od stanu cache (panel B)],
  image("wykresy/fazy_lcp_cache.svg", width: 99%),
) <rys:fazy>

Panel B rysunku 5 pokazuje dodatkowo, jak silnie wyniki zależą od mechanizmów buforowania. Przy ponownych odwiedzinach (*Smartfon LTE (powrót)*) sześć podstron pobiera z sieci *0 KB* i osiąga ocenę *96 do 100 pkt* (LCP 0,83 do 1,75 s), a jedynie niebuforowane *Aktualności* wymagają pobrania *106 KB*. Z drugiej strony wyłączenie pamięci podręcznej WP Rocket (wraz z leniwym ładowaniem teł i obrazów) powoduje na stronie *Kadra i trenerzy* skok transferu z *2918 KB* (96 żądań) aż do *15 367 KB (15,0 MB)* przy *352 żądaniach*.

#figure(
  kind: image,
  caption: [Waga zasobów po przewinięciu strony z liczbą żądań (panel A) oraz złożoność drzewa DOM (panel B)],
  image("wykresy/zasoby_dom.svg", width: 99%),
) <rys:zasoby>

Zapis pełnego ruchu sieciowego (rysunek 6) potwierdza, że w całym serwisie *nie znaleźliśmy żadnego obrazu w formacie WebP ani AVIF* (`0 KB`). Cały ruch graficzny przypada na tradycyjne pliki PNG i JPEG (po przewinięciu strony od 378 KB na Aktualnościach do 3600 KB na stronie głównej). Na *Katalogu kierunków A-Z* przeglądarka ładuje aż *27 przeskalowanych miniatur* (np. obrazy 1024x683 px wyświetlane w ramce 310x206 px, czyli ponad trzy razy większe niż potrzeba). Strona *Kadra i trenerzy* przekracza z kolei ponad dwuipółkrotnie zalecany limit złożoności dokumentu: buduje drzewo z *4128 węzłów DOM* i po przewinięciu wykonuje *258 żądań HTTP*. Dodatkowo audyt wykazał od *191 do 316 KB* nieużywanego kodu JavaScript na każdą podstronę.

// ==================== 5. PROBLEMY I REKOMENDACJE ====================
= Zestawienie wykrytych problemów i rekomendacje naprawcze

Na podstawie wszystkich zebranych dowodów sporządziliśmy uporządkowaną listę siedmiu zidentyfikowanych uchybień (tabela 4). Priorytet *P1* oznacza problem o największym wpływie na wydajność, stabilność lub spójność techniczną serwisu, *P2* średni priorytet wdrożeniowy, a *P3* poprawki poprawiające komfort i dostępność.

#figure(
  kind: table,
  caption: [Priorytetowy wykaz problemów i proponowanych działań naprawczych],
  table(
    columns: (9%, 9%, 25%, 57%),
    align: (left, center, left, left),
    [*Nr*], [*Prior.*], [*Zakres*], [*Problem oraz zalecana zmiana*],
    [`U-1`], [*P1*], [Wszystkie podstrony], [3 błędne adresy ikon zwracające HTTP 404 (ok. 250 KB straty na odsłonę) oraz uruchamianie `doing_wp_cron` na froncie. Dopisać brakujący prefiks `https://` w szablonie i przenieść cron do harmonogramu systemowego.],
    [`U-2`], [*P1*], [Aktualności], [Brak buforowania WP Rocket (`0/10` trafień, TTFB 674,7 ms, 74 pkt na pełnym łączu). Sprawdzić reguły wykluczeń wtyczki i włączyć cache dla listy wpisów.],
    [`U-3`], [*P1*], [Kadra i trenerzy], [4128 węzłów DOM oraz skok TTFB do 3794 ms i 15,0 MB transferu bez cache. Wdrożyć paginację lub ładowanie kart wykładowców partiami po stronie klienta.],
    [`U-4`], [*P2*], [Wszystkie podstrony], [Brak formatów WebP/AVIF (0 KB) oraz 27 przeskalowanych miniatur w katalogu A-Z. Włączyć automatyczną konwersję mediów i poprawne atrybuty `srcset`.],
    [`U-5`], [*P2*], [Katalog A-Z, Aktualności], [Baner zgód Cookiebot wydłuża LCP do 10,86–11,04 s na smartfonie LTE. Zmienić rozmiar lub sposób ładowania komunikatu zgód oraz ograniczyć nieużywany JS (191–316 KB).],
    [`U-6`], [*P2*], [Konfiguracja Apache], [Brak 6 badanych nagłówków bezpieczeństwa HTTP (HSTS, CSP, `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`). Dodać je w konfiguracji serwera lub pliku `.htaccess`.],
    [`U-7`], [*P3*], [WCAG i menu mobilne], [Średnio 85,9 pkt w dostępności oraz brak zmiany `aria-expanded` w teście `TF-1`. Uzupełnić teksty `alt`, etykiety przycisków, kontrast i zweryfikować działanie menu na telefonie.],
  )
) <tab:rekomendacje>

Najbardziej opłacalnym działaniem na start jest usunięcie błędu `U-1` oraz włączenie cache na Aktualnościach (`U-2`). Obie poprawki nie wymagają przebudowy wyglądu serwisu, a od razu eliminują błędy 404 w konsoli, redukują ok. 250 KB zbędnego transferu na każdej odsłonie i sprowadzają czas odpowiedzi Aktualności poniżej 60 ms. W drugim kroku warto zoptymalizować obrazy i stronę kadry (`U-3`, `U-4`), ponieważ właśnie one najsilniej obciążają użytkowników łączących się z telefonów. Uzupełnienie nagłówków bezpieczeństwa (`U-6`) oraz opisów dostępności (`U-7`) domknie poprawki od strony bezpieczeństwa i zgodności ze standardami WCAG 2.1.

// ==================== 6. ZAKOŃCZENIE ====================
= Zakończenie

Przeprowadzone badania pozwoliły odpowiedzieć na wszystkie pytania postawione we wstępie. Portal *Centrum Studiów Podyplomowych WSIiZ* dysponuje nowoczesnym transportem HTTP/2, dobrze radzi sobie z obsługą interakcji po załadowaniu (INP poniżej 36 ms, TBT do 65 ms na urządzeniach mobilnych) oraz zapewnia sprawne działanie wyszukiwarki, filtrów AJAX w katalogu kierunków i rozwijanego programu zajęć.

Jednocześnie ujawniliśmy kilka wyraźnych słabych punktów. Czas odpowiedzi serwera spełnia próg 600 ms na sześciu z siedmiu podstron wyłącznie dzięki pamięci WP Rocket; bez niej każda z nich przekracza ten limit, a strona kadry zwalnia niemal 75-krotnie. Aktualności pozostają w ogóle poza cache, co pogarsza ich ocenę nawet na bardzo szybkim łączu komputerowym. Na telefonach z łączem LTE główną barierą dla szybkiego LCP nie jest ciężki JavaScript, lecz brak nowoczesnych formatów graficznych (WebP/AVIF), duże obrazy tła oraz spóźnione wyświetlanie okna zgód Cookiebot. Dodatkowo wszystkie podstrony obciążone są trzema błędnymi żądaniami HTTP 404 i nie wysyłają podstawowych nagłówków bezpieczeństwa.

Podstawowym ograniczeniem zrealizowanego eksperymentu jest wykonanie pomiarów z jednej lokalizacji, w jednym oknie czasowym oraz przy symulowanych parametrach łącza w Lighthouse. Nie analizowaliśmy też rzeczywistych statystyk terenowych użytkowników (CrUX) ani zachowania serwera pod równoczesnym obciążeniem wielu sesji. Mimo to przygotowany zestaw testów pozwala w prosty sposób powtórzyć całą procedurę po wdrożeniu zaleceń i obiektywnie zmierzyć skalę uzyskanej poprawy.

// ==================== BIBLIOGRAFIA ====================
#pagebreak()
#heading(numbering: none)[Bibliografia]
#set par(first-line-indent: 0pt, hanging-indent: 1.8em)

[1] Google web.dev, *Web Vitals*, https://web.dev/articles/vitals (dostęp: 19.12.2026).

[2] Google web.dev, *Interaction to Next Paint (INP)*, https://web.dev/articles/inp (dostęp: 19.12.2026).

[3] Chrome for Developers, *Lighthouse performance scoring*, https://developer.chrome.com/docs/lighthouse/performance/performance-scoring (dostęp: 19.12.2026).

[4] GoogleChrome, *Lighthouse User Flows*, https://github.com/GoogleChrome/lighthouse/blob/main/docs/user-flows.md (dostęp: 19.12.2026).

[5] GoogleChrome, *Network and CPU Throttling in Lighthouse*, https://github.com/GoogleChrome/lighthouse/blob/main/docs/throttling.md (dostęp: 19.12.2026).

[6] W3C, *Web Content Accessibility Guidelines (WCAG) 2.1*, https://www.w3.org/TR/WCAG21/ (dostęp: 19.12.2026).

[7] OWASP Foundation, *OWASP Secure Headers Project*, https://owasp.org/www-project-secure-headers/ (dostęp: 19.12.2026).

[8] WP Media, *WP Rocket Documentation*, https://docs.wp-rocket.me/ (dostęp: 19.12.2026).

[9] R. Fielding, M. Nottingham, J. Reschke, *HTTP Caching*, RFC 9111, IETF, 2022.

[10] M. Thomson, C. Benfield, *HTTP/2*, RFC 9113, IETF, 2022.

// ==================== SPISY ====================
#v(1.2cm)
#outline(title: text(size: 13.5pt, weight: "bold")[Spis rysunków], target: figure.where(kind: image))
#v(0.8cm)
#outline(title: text(size: 13.5pt, weight: "bold")[Spis tabel], target: figure.where(kind: table))

// ==================== ZAŁĄCZNIK 1 ====================
#pagebreak()
#heading(numbering: none)[Załącznik 1. Szczegółowe wyniki pomiarów Lighthouse]
#par(first-line-indent: 0pt)[
  W tabeli 5 zestawiliśmy mediany z trzech niezależnych przebiegów dla każdej z siedmiu badanych podstron, pogrupowane według podstrony (łącznie 56 wariantów pomiarowych i 168 raportów JSON). Czasy podano w milisekundach, a transfer sieciowy w kilobajtach.
]

#let cwv-data = csv("../dane/lighthouse/cwv-tabela.csv").slice(1)
#let prof-names = (
  "lte-zimny": "Smartfon LTE",
  "3g-zimny": "Smartfon 3G",
  "pc-zimny": "Komputer (10 Mb/s)",
  "pc-pelny": "Komputer (pełne łącze)",
  "lte-powrot": "Smartfon LTE (powrót)",
  "pc-powrot": "Komputer (powrót)",
  "lte-bez-cache": "Smartfon LTE (bez cache)",
  "pc-bez-cache": "Komputer (bez cache)",
)
#let view-order = (
  ("strona-glowna", "Strona główna (/)"),
  ("katalog-kierunkow", "Katalog kierunków A-Z (/studia-podyplomowe-lista-a-z/)"),
  ("dzial-informatyka", "Dział Informatyka (/kategoria-studiow/informatyka/)"),
  ("opis-kierunku", "Opis kierunku (/studia-podyplomowe/cyberbezpieczenstwo-systemow-informatycznych/)"),
  ("kadra", "Kadra i trenerzy (/kadra-trenerzy/)"),
  ("aktualnosci", "Aktualności (/aktualnosci/)"),
  ("rekrutacja", "Rekrutacja (/rekrutacja/)"),
)

#let grouped-rows = view-order.map(pair => {
  let vid = pair.at(0)
  let vtitle = pair.at(1)
  let rows = cwv-data.filter(r => r.at(1) == vid)
  (
    (table.cell(colspan: 10, fill: rgb("#F2F2F2"), align: left)[#text(size: 8.5pt, weight: "bold")[#vtitle]]),
    ..rows.map(r => (
      text(size: 8.1pt)[#prof-names.at(r.at(0), default: r.at(0))],
      text(size: 8.1pt)[#r.at(3)],
      text(size: 8.1pt)[#r.at(4)],
      text(size: 8.1pt)[#r.at(5)],
      text(size: 8.1pt)[#r.at(6)],
      text(size: 8.1pt)[#r.at(7).replace(".", ",")],
      text(size: 8.1pt)[#r.at(8)],
      text(size: 8.1pt)[#r.at(9)],
      text(size: 8.1pt)[#r.at(10)],
      text(size: 8.1pt)[#r.at(11)],
    )).flatten()
  )
}).flatten()

#figure(
  kind: table,
  caption: [Medianowe wartości metryk Lighthouse pogrupowane według podstron],
  table(
    columns: (27%, 8.5%, 8%, 8%, 7%, 8%, 8%, 8%, 9%, 8.5%),
    align: (left, right, right, right, right, right, right, right, right, right),
    inset: (x: 4pt, y: 1.9pt),
    table.header(
      [*Scenariusz pomiarowy*], [*Score*], [*FCP*], [*LCP*], [*TBT*], [*CLS*], [*SI*], [*TTFB*], [*KB*], [*Żąd.*],
    ),
    ..grouped-rows
  )
) <tab:zalacznik>
