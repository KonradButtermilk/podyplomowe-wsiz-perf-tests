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
  footer: context align(center)[#text(size: 10pt, fill: black)[#counter(page).display()]],
)
#counter(page).update(1)

#outline(title: text(size: 15pt, weight: "bold")[Spis treści], indent: 1.5em, depth: 2)

// ==================== 1. WSTĘP ====================
= Wstęp

Niniejsze opracowanie stanowi dokumentację projektu zaliczeniowego z przedmiotu *Testowanie i jakość oprogramowania*, zrealizowanego na kierunku Informatyka (specjalność Technologie internetowe i mobilne) w Wyższej Szkole Informatyki i Zarządzania w Rzeszowie. Jako obiekt badań wybraliśmy działający produkcyjnie serwis ofertowy *Centrum Studiów Podyplomowych WSIiZ*, dostępny pod adresem `https://podyplomowe.wsiz.edu.pl/`.

Wybór tego portalu nie był przypadkowy. W odróżnieniu od prostych stron informacyjnych, serwis CSP WSIiZ pełni funkcję katalogu usług edukacyjnych oraz narzędzia wspierającego rekrutację. Osoby zainteresowane studiami podyplomowymi lub szkoleniami przeglądają go zarówno z komputerów biurowych, jak i z telefonów w sieci komórkowej. Strona łączy w sobie kilka różnych typów widoków: stronę główną z dużymi sekcjami graficznymi, interaktywny katalog kierunków z dynamicznymi filtrami AJAX, szczegółowe opisy programów zajęć z rozwijanymi sekcjami, bardzo rozbudowany wykaz wykładowców oraz dział aktualności. Takie zróżnicowanie pozwala zaobserwować typowe problemy występujące w rozbudowanych wdrożeniach systemu WordPress.

Głównym celem projektu była rzetelna ocena jakości technicznej serwisu oparta na powtarzalnych pomiarach, bez odwoływania się do subiektywnych wrażeń. Pracę podzieliliśmy na cztery obszary badawcze: poprawność podstawowych funkcji użytkownika (testy E2E), dostępność cyfrową wraz z bezpieczeństwem nagłówków HTTP, czas odpowiedzi serwera z uwzględnieniem buforowania oraz szybkość renderowania po stronie przeglądarki według metryk Core Web Vitals. Na tej podstawie sformułowaliśmy cztery pytania badawcze:

+ Czy warstwa serwerowa utrzymuje czas odpowiedzi (TTFB) poniżej 600 ms na wszystkich typowych podstronach, zarówno w domyślnej konfiguracji, jak i po ominięciu pamięci podręcznej?
+ Który czynnik najsilniej wydłuża ładowanie pierwszego ekranu na telefonach: wykonywanie skryptów JavaScript, rozmiar plików graficznych czy opóźnione wyświetlanie elementów zewnętrznych?
+ Czy podstawowe interakcje (menu mobilne, filtrowanie katalogu kierunków, wyszukiwarka, rozwijanie programu studiów) oraz podstawowe mechanizmy ochronne HTTP działają poprawnie?
+ Jak portal wypada w ocenie dostępności cyfrowej WCAG 2.1, dobrych praktyk oraz podstawowych wymogów SEO?

Ze względu na fakt, że portal działa w produkcyjnej infrastrukturze uczelni, wszystkie badania zaprojektowaliśmy jako ściśle nieinwazyjne. Zrezygnowaliśmy z testów obciążeniowych i przeciążeniowych, a także z operacji zapisu danych (formularzy kontaktowych i zgłoszeniowych). W badaniu czasu odpowiedzi serwera kolejne żądania HTTPS wysyłaliśmy pojedynczo z półtorasekundowym odstępem, aby nie obciążać serwera WWW ani zapory aplikacyjnej.

Dokument ma następującą strukturę. W rozdziale 2 opisujemy architekturę techniczną portalu, dobrane podstrony, plan badań oraz własne narzędzie pomiarowe. Rozdział 3 zawiera wyniki testów funkcjonalnych E2E, pomiarów interaktywności INP, analizę błędów HTTP 404, brakujących nagłówków bezpieczeństwa oraz audytu dostępności i SEO. Rozdział 4 poświęcony jest wydajności warstwy serwerowej i działaniu pamięci podręcznej WP Rocket oraz przeglądarki. W rozdziale 5 przedstawiamy wyniki Core Web Vitals, fazy LCP, strukturę zasobów, złożoność drzewa DOM oraz bilans reguł SLA. Rozdział 6 zawiera uporządkowany wykaz uchybień wraz z gotowymi wskazówkami wdrożeniowymi, a rozdział 7 podsumowuje wyniki i ograniczenia pracy. Szczegółowe tabele pomiarowe dla wszystkich 56 wariantów zebraliśmy w załączniku 1.

// ==================== 2. PRZEDMIOT BADAŃ ====================
= Przedmiot badań i środowisko pomiarowe

== Architektura techniczna serwisu CSP WSIiZ

Rozpoznanie techniczne przeprowadziliśmy metodą czarnej skrzynki na podstawie nagłówków odpowiedzi HTTP, treści dokumentów HTML oraz zarejestrowanych archiwów ruchu sieciowego HAR. Poniżej zestawiamy główne warstwy tworzące badany portal:

- *Serwer WWW i warstwa transportowa.* Odpowiedzi HTTP zawierają nagłówek `Server: Apache`. W przeciwieństwie do starszych podportali uczelni, serwer poprawnie negocjuje protokół *HTTP/2* (`h2`) dla wszystkich zasobów ładowanych z domeny `podyplomowe.wsiz.edu.pl`. Multipleksowanie zapytań na jednym połączeniu TCP eliminuje wąskie gardło limitu sześciu równoległych połączeń charakterystyczne dla HTTP/1.1. Wszystkie zasoby tekstowe powyżej 1 KB są kompresowane przy użyciu `gzip`.
- *System CMS i szablon.* Serwis zbudowano na platformie *WordPress* z motywem potomnym `oceanwp-child` opartym na popularnym motywie OceanWP. Za budowanie widoków katalogu kierunków, dynamiczne filtrowanie oraz układ części podstron odpowiada pakiet *Toolset* (moduły Views i Blocks).
- *Pamięć podręczna.* Po stronie serwera działa wtyczka *WP Rocket*, która zapisuje wygenerowane przez PHP strony jako statyczne pliki HTML i wstawia w stopce dokumentu komentarz `Debug: cached@<znacznik>`. Wtyczka zajmuje się także minifikacją części arkuszy stylów i skryptów oraz leniwym ładowaniem obrazów tła (atrybuty `data-rocket-lazy-bg-*`).
- *Usługi zewnętrzne i skrypty śledzące.* Na każdej badanej podstronie ładowane są zasoby firm trzecich: system zarządzania zgodami na pliki cookies *Cookiebot* (`consent.cookiebot.com`), *Google Tag Manager* (kontener `GTM-TBX4Q5M`), *Google Analytics 4*, skrypty reklamowe Google Ads oraz czcionki *Google Fonts* (`fonts.googleapis.com` i `fonts.gstatic.com`, serwowane po protokole HTTP/3).

== Charakterystyka wytypowanych podstron i plan eksperymentu

Testowanie wyłącznie strony głównej często daje fałszywy obraz stanu całej witryny, ponieważ strony katalogowe, szczegółowe i listy osób korzystają z innych szablonów i zapytań do bazy danych. Do pomiarów wytypowaliśmy więc siedem reprezentatywnych widoków:

+ *Strona główna* (`/`): wizytówka portalu z rozbudowaną sekcją otwierającą, zdjęciem głównym (hero), blokami informacyjnymi i karuzelą.
+ *Katalog kierunków A-Z* (`/studia-podyplomowe-lista-a-z/`): kluczowy widok ofertowy z filtrami kategorii, formy studiów oraz terminu rozpoczęcia zajęć obsługiwanymi bez przeładowania przez AJAX (Toolset).
+ *Dział tematyczny Informatyka* (`/kategoria-studiow/informatyka/`): przykład archiwum taksonomii grupującego kierunki z jednej dziedziny.
+ *Opis kierunku* (`/studia-podyplomowe/cyberbezpieczenstwo-systemow-informatycznych/`): szczegółowa karta pojedynczego kierunku z nagłówkiem oraz rozwijaną sekcją programu studiów.
+ *Kadra i trenerzy* (`/kadra-trenerzy/`): bardzo rozbudowany wykaz wykładowców i praktyków zawierający dziesiątki kart ze zdjęciami i opisami.
+ *Aktualności* (`/aktualnosci/`): standardowe archiwum wpisów prezentujące bieżące wydarzenia i komunikaty.
+ *Rekrutacja* (`/rekrutacja/`): strona informacyjna z zasadami zapisów oraz dużym tłem graficznym w górnej części ekranu.

W sondzie czasu odpowiedzi serwera uwzględniliśmy dodatkowo dwa adresy dynamiczne, których z definicji nie można w pełni statycznie buforować: wyszukiwarkę (`/?s=informatyka`) oraz punkt końcowy REST API WordPressa (`/wp-json/wp/v2/posts?per_page=5`). Pełny plan prac oraz progi akceptacji dla poszczególnych obszarów przedstawia tabela 1.

#figure(
  kind: table,
  caption: [Plan badań i przyjęte kryteria oceny],
  table(
    columns: (23%, 44%, 33%),
    align: (left, left, left),
    [*Obszar badania*], [*Zakres i liczba pomiarów*], [*Przyjęte kryterium*],
    [Testy funkcjonalne E2E], [6 przypadków (`TF-1` do `TF-6`) w przeglądarce headless oraz 10 sesji interakcji (INP)], [poprawne działanie funkcji; INP <= 200 ms],
    [Dostępność i SEO], [audyt 7 podstron w profilu komputerowym (WCAG 2.1, dobre praktyki, SEO)], [wynik >= 90 pkt w każdej kategorii],
    [Czas odpowiedzi serwera], [160 pojedynczych żądań HTTPS (10 z cache, 10 bez cache na podstronę oraz 2 adresy dynamiczne)], [TTFB <= 600 ms (krytyczny > 1000 ms)],
    [Core Web Vitals], [56 kombinacji (7 podstron x 8 scenariuszy) po 3 serie, łącznie 168 raportów Lighthouse], [LCP <= 2,5 s; FCP <= 1,8 s; TBT <= 200 ms; CLS <= 0,10; Score >= 90],
    [Ruch sieciowy i DOM], [7 archiwów HAR po przewinięciu strony, protokoły, obrazy, nagłówki ochronne, węzły DOM], [limit <= 1500 węzłów DOM; formaty WebP/AVIF; komplet nagłówków],
    [Weryfikacja SLA], [automatyczne sprawdzenie 196 reguł na podstawie zebranych median], [brak błędów krytycznych (`FAIL`)],
  )
) <tab:plan>

== Projekt autorskiego narzędzia pomiarowego i stanowisko testowe

Wszystkie eksperymenty wykonaliśmy za pomocą własnego pakietu skryptów napisanego w języku JavaScript (Node.js, moduły ES). Wspólna konfiguracja znajduje się w pliku `src/settings.js`, dzięki czemu zmiana listy podstron lub progów oceny automatycznie obejmuje wszystkie moduły. Poszczególne testy uruchamiane są przez jednolity punkt wejścia `src/cli.js` (rysunek 1).

#figure(
  kind: image,
  caption: [Przepływ danych w przygotowanym pakiecie pomiarowym],
  image("wykresy/schemat_narzedzia.svg", width: 99%),
) <rys:schemat>

W badaniu Lighthouse wykorzystaliśmy osiem scenariuszy łączących typ urządzenia, ograniczenia sieciowe oraz stan pamięci podręcznej przeglądarki i serwera:

- *Smartfon LTE*: ekran 412x823 px, spowolnienie procesora x4, opóźnienie RTT 150 ms, przepustowość 1,6 Mb/s, zimny cache;
- *Smartfon 3G*: ekran 412x823 px, spowolnienie procesora x4, opóźnienie RTT 300 ms, przepustowość 700 kb/s, zimny cache;
- *Komputer (10 Mb/s)*: ekran 1350x940 px, brak spowolnienia procesora, RTT 40 ms, przepustowość 10 Mb/s, zimny cache;
- *Komputer (pełne łącze)*: ekran 1350x940 px, pomiar bez sztucznego ograniczania sieci i CPU;
- *Smartfon LTE (powrót)* i *Komputer (powrót)*: ponowne odwiedziny poprzedzone przebiegiem przygotowawczym napełniającym pamięć podręczną przeglądarki;
- *Smartfon LTE (bez cache)* i *Komputer (bez cache)*: wymuszenie ominięcia WP Rocket przez dodanie unikalnego parametru `?nocache=<znacznik>`.

Dla każdej z 56 kombinacji wykonaliśmy trzy niezależne przebiegi (łącznie 168 raportów JSON) i wyznaczyliśmy medianę, aby ograniczyć wpływ chwilowych wahań sieci. Dodatkowo w module `cwv-benchmark.js` zaimplementowaliśmy odczyt czterech faz LCP z audytu `largest-contentful-paint-element`, co pozwoliło dokładnie rozdzielić czas oczekiwania na serwer od pobierania obrazu i opóźnienia renderowania (listing 1).

#figure(
  kind: raw,
  caption: [Ekstrakcja czterech symulowanych faz LCP z raportu Lighthouse (`src/suites/cwv-benchmark.js`)],
  ```js
  function readLcpPhases(lhr) {
    const legacy = lhr.audits?.['largest-contentful-paint-element']?.details?.items ?? [];
    for (const block of legacy) {
      if (!Array.isArray(block.items)) continue;
      const rows = block.items.filter((x) => x.timing !== undefined);
      if (!rows.length) continue;
      const pick = (re) => roundTo(rows.find((x) => re.test(String(x.phase ?? '')))?.timing ?? null, 1);
      return {
        ttfb: pick(/ttfb|first byte/i),
        loadDelay: pick(/load delay/i),
        loadTime: pick(/load time|duration/i),
        renderDelay: pick(/render delay/i),
      };
    }
    return { ttfb: null, loadDelay: null, loadTime: null, renderDelay: null };
  }
  ```
) <lst:lcp>

Wszystkie pomiary, zestawienia liczbowe i wykresy prezentowane w dalszej części pracy pochodzą z badań własnych przeprowadzonych 19 grudnia 2026 r. na komputerze z systemem Windows 11 (`win32 10.0.26200`), w środowisku Node.js `v26.13.0`, z przeglądarką Microsoft Edge 159 w trybie `headless=new` (silnik Chromium) oraz bibliotekami Lighthouse `12.8.2` i `puppeteer-core`. Zmierzony wskaźnik wydajności maszyny testowej wyniósł `BenchmarkIndex = 5532,0`. Wykresy wykonaliśmy w Pythonie (`matplotlib`) w formacie wektorowym SVG. Kod źródłowy narzędzia, surowe dane pomiarowe oraz źródło niniejszego dokumentu znajdują się w repozytorium `https://github.com/KonradButtermilk/podyplomowe-wsiz-perf-tests`.

// ==================== 3. FUNKCJONALNOŚĆ, WCAG I BEZPIECZEŃSTWO ====================
= Weryfikacja funkcjonalna, dostępność cyfrowa i bezpieczeństwo HTTP

== Przebieg i wyniki automatycznych testów funkcjonalnych E2E

Ocenę serwisu rozpoczęliśmy od sprawdzenia, czy podstawowe funkcje dostępne dla kandydata na studia działają zgodnie z przeznaczeniem. Przy użyciu biblioteki `puppeteer-core` napisaliśmy moduł `src/suites/functional-e2e.js`, który uruchamia sześć automatycznych przypadków testowych (`TF-1` do `TF-6`) i mierzy czas wykonania każdego kroku. Fragment odpowiedzialny za testowanie filtra AJAX oraz wykrywanie błędnych żądań graficznych pokazuje listing 2.

#figure(
  kind: raw,
  caption: [Fragment testu filtra Toolset AJAX i kontroli obrazów (`src/suites/functional-e2e.js`)],
  ```js
  // TF-2: Filtrowanie katalogu A-Z (Toolset AJAX)
  const sel = document.querySelector('#wpv-kategoria-studiow-v1');
  const countLinks = () => document.querySelectorAll('a[href*="/studia-podyplomowe/"]').length;
  const before = countLinks();
  const itOpt = [...sel.options].find((o) => /informatyk/i.test(o.textContent || ''));
  sel.value = itOpt.value;
  sel.dispatchEvent(new Event('change', { bubbles: true }));
  await new Promise((r) => setTimeout(r, 2200));
  const after = countLinks();

  // TF-5: Przechwytywanie odpowiedzi HTTP >= 400 dla obrazów
  page.on('response', (res) => {
    if (res.request().resourceType() === 'image' && res.status() >= 400) {
      badImgs.push(`${res.status()} ${res.url().replace(SITE_ORIGIN, '')}`);
    }
  });
  ```
) <lst:e2e>

Zbiorcze wyniki wszystkich sześciu przypadków testowych zebraliśmy w tabeli 2. Trzy testy zakończyły się wynikiem pozytywnym (`PASS`), a trzy ujawniły rzeczywiste problemy (`FAIL`).

#figure(
  kind: table,
  caption: [Wyniki automatycznych testów funkcjonalnych i kontrolnych],
  table(
    columns: (9%, 28%, 10%, 11%, 42%),
    align: (left, left, center, right, left),
    [*Kod*], [*Przypadek testowy*], [*Wynik*], [*Czas*], [*Zaobserwowane zachowanie*],
    [`TF-1`], [Menu mobilne (Mega Menu)], [*FAIL*], [1141 ms], [`aria-expanded`: `false` -> `false` po pierwszym kliknięciu],
    [`TF-2`], [Filtr AJAX katalogu A-Z], [PASS], [3505 ms], [Kategoria „Informatyka”: liczba linków 47 -> 13],
    [`TF-3`], [Wyszukiwarka `/?s=informatyka`], [PASS], [1411 ms], [HTTP 200, 88 pasujących elementów na stronie],
    [`TF-4`], [Akordeon programu studiów], [PASS], [2034 ms], [Sekcja `#container_program`: 0 px -> 4207 px],
    [`TF-5`], [Ładowanie obrazów (brak 404)], [*FAIL*], [1263 ms], [3 obrazy zwracają HTTP 404 (podwojona domena)],
    [`TF-6`], [Nagłówki bezpieczeństwa HTTP], [*FAIL*], [388 ms], [Brak 4/4 badanych nagłówków ochronnych],
  )
) <tab:e2e>

Pozytywnie wypadły wszystkie testy związane z przeglądaniem oferty. Dynamiczny filtr w katalogu kierunków (`TF-2`) bez przeładowania strony poprawnie zawęził liczbę odnośników do kierunków z 47 do 13 dla wybranej kategorii „Informatyka”. Wyszukiwarka pełnotekstowa (`TF-3`) odpowiedziała kodem HTTP 200 i zwróciła 88 pasujących elementów. Z kolei na karcie kierunku *Cyberbezpieczeństwo systemów informatycznych* (`TF-4`) przycisk rozwijający program zajęć poprawnie otworzył kontener `#container_program`, zwiększając jego wysokość z 0 px do 4207 px.

Test `TF-1` zakończył się niepowodzeniem: w widoku mobilnym `412x823 px` pierwsze kliknięcie w przycisk menu (`button[aria-controls="mega-menu-main_menu"]`) nie spowodowało zmiany atrybutu `aria-expanded`. Przyczyną może być warstwa okna zgód Cookiebot ładowana ponad nawigacją lub opóźniona inicjalizacja skryptu obsługującego menu. Z perspektywy użytkownika telefonu oznacza to konieczność sprawdzenia zachowania nawigacji w realnym urządzeniu.

Uzupełnieniem testów funkcjonalnych było dziesięć sesji *User Flows* (5 dla profilu mobilnego LTE oraz 5 dla poprawnego profilu komputerowego `1350x940 px`). W sesjach zawierających kliknięcia zmierzone opóźnienie reakcji *INP* wyniosło: *17,0 ms* podczas pierwszej wizyty na stronie głównej (smartfon LTE), *33,8 ms* podczas rozwijania programu kierunku (smartfon LTE) oraz *35,7 ms* w analogicznym scenariuszu na komputerze. Czas blokowania wątku głównego (*TBT*) nie przekroczył w tych interakcjach *2 ms*, co potwierdza bardzo dobrą płynność obsługi interfejsu po jego załadowaniu.

== Analiza defektów HTTP 404, wyzwalania `wp-cron` oraz braków w nagłówkach ochronnych

Test `TF-5` oraz późniejsza analiza plików HAR ujawniły powtarzalny błąd wdrożeniowy występujący na *każdej z siedmiu badanych podstron*. Trzy odwołania do ikon w szablonie zostały zapisane bez schematu `https://`. W konsekwencji przeglądarka traktuje nazwę hosta jak nazwę podkatalogu i wysyła żądania pod błędne adresy z podwojoną domeną:

- `.../podyplomowe.wsiz.edu.pl/wp-content/uploads/2023/11/Vector.png` (HTTP 404, ok. 85 KB HTML),
- `.../podyplomowe.wsiz.edu.pl/wp-content/uploads/2023/11/Vector1.png` (HTTP 404, ok. 85 KB HTML),
- `.../podyplomowe.wsiz.edu.pl/wp-content/uploads/2023/11/Instagram_Glyph_White-1.png` (HTTP 404, ok. 85 KB HTML).

Zamiast plików graficznych o wadze kilku kilobajtów serwer generuje trzy pełne strony błędu WordPressa, co marnuje około *250 KB* transferu na każdej odsłonie i zaśmieca konsolę błędów przeglądarki. Dodatkowo w adresie żądania `Vector1.png` pojawił się parametr `?doing_wp_cron=...`. Oznacza to, że harmonogram zadań WordPressa (`WP-Cron`) nie jest wyłączony z ruchu publicznego i bywa uruchamiany synchronicznie przez zwykłe wizyty użytkowników, co obciąża interpreter PHP i wydłuża czas odpowiedzi.

W teście `TF-6` sprawdziliśmy obecność czterech podstawowych nagłówków ochronnych HTTP rekomendowanych przez projekt OWASP [7]. Żaden z nich nie był zwracany przez serwer. Audyt `network-inspector.js` potwierdził brak dwóch kolejnych nagłówków. Łącznie na badanym portalu brakuje sześciu mechanizmów zabezpieczających po stronie przeglądarki:

- `Strict-Transport-Security` (HSTS): wymusza łączenie się wyłącznie po HTTPS i chroni przed atakami typu SSL stripping.
- `Content-Security-Policy` (CSP): ogranicza dozwolone źródła skryptów, stylów i zasobów zewnętrznych, zmniejszając skutki ewentualnych podatności XSS.
- `X-Frame-Options`: zapobiega osadzaniu witryny w ramce `<iframe>` na obcej domenie (ochrona przed clickjackingiem).
- `X-Content-Type-Options`: wartość `nosniff` blokuje zgadywanie typu MIME przez przeglądarkę.
- `Referrer-Policy`: ogranicza zakres adresu przekazywanego w nagłówku `Referer` przy przejściu na zewnętrzne serwisy.
- `Permissions-Policy`: pozwala jawnie zablokować dostęp skryptów firm trzecich do wrażliwych API przeglądarki (kamera, mikrofon, geolokalizacja).

== Audyt dostępności cyfrowej WCAG 2.1, dobrych praktyk oraz SEO

Dla wszystkich siedmiu podstron przeprowadziliśmy w profilu komputerowym audyt trzech dodatkowych kategorii Lighthouse: dostępności cyfrowej (opartej na wybranych regułach WCAG 2.1 [6]), dobrych praktyk oraz SEO. Wyniki zestawiliśmy na rysunku 2 obok oceny wydajności.

#figure(
  kind: image,
  caption: [Oceny dostępności WCAG, dobrych praktyk, SEO oraz wydajności na tle progu 90 pkt],
  image("wykresy/oceny_jakosci.svg", width: 97%),
) <rys:jakosc>

Średnie oceny wyniosły *85,9 pkt* dla dostępności cyfrowej, *96,0 pkt* dla dobrych praktyk oraz *88,0 pkt* dla SEO. Choć nie są to wyniki krytyczne, żadna z badanych podstron nie przekroczyła progu 90 pkt w kategorii dostępności (rozpiętość od 83 do 89 pkt). Analiza szczegółowych raportów wskazuje na kilka powtarzających się barier:

- *Brak opisów alternatywnych grafik (`image-alt`)*: wykryto na wszystkich 7 podstronach; utrudnia to korzystanie z portalu osobom używającym czytników ekranu i jednocześnie obniża ocenę SEO.
- *Nieopisane przyciski i linki (`button-name`, `link-name`)*: występują głównie w nawigacji, elementach społecznościowych i przełącznikach na stronie głównej.
- *Niewystarczający kontrast tekstu (`color-contrast`)*: powtarza się na każdej z siedmiu podstron, najczęściej przy napisach umieszczonych na zdjęciach w tle lub jasnych etykietach.
- *Błędy formularzy, nagłówków i ról ARIA*: na katalogu kierunków A-Z oraz stronie kadry pola filtrów nie mają przypisanych dostępnych etykiet (`select-name`), na katalogu A-Z i opisie kierunku zaburzono hierarchię nagłówków (`heading-order`), a na stronie głównej zastosowano nieprawidłową rolę ARIA (`aria-allowed-role`). Na stronie kadry odnotowano ponadto zbyt małe pola dotykowe części odnośników (`target-size`).

W kategorii *Dobre praktyki* wszystkie siedem podstron uzyskało identyczną ocenę *96 pkt*. Jedyne powtarzające się potrącenie dotyczy błędów logowanych w konsoli przeglądarki, których głównym źródłem są opisane wcześniej odpowiedzi HTTP 404. W kategorii *SEO* trzy podstrony (`strona-glowna`, `katalog-kierunkow`, `rekrutacja`) uzyskały *92 pkt*, a pozostałe cztery po *85 pkt* z uwagi na brakujące atrybuty `alt` przy obrazach.

// ==================== 4. WYDAJNOŚĆ SERWEROWA ====================
= Badania wydajnościowe warstwy serwerowej i buforowania

== Pomiar faz połączenia HTTPS i czasu odpowiedzi TTFB

Aby oddzielić szybkość serwera WWW od zachowania przeglądarki, przygotowaliśmy sondę `src/suites/backend-probe.js` wykorzystującą standardowe moduły `node:https` oraz `node:zlib`. Każde żądanie wykonywaliśmy na świeżym połączeniu TCP/TLS (`agent: false`), rejestrując moment rozwiązania DNS, nawiązania TCP, zakończenia negocjacji TLS oraz otrzymania pierwszych nagłówków odpowiedzi (TTFB). Ponieważ serwer przesyła dokumenty z kompresją `gzip`, skrypt dekompresuje treść przed sprawdzeniem komentarza `Debug: cached@` wstawianego przez wtyczkę WP Rocket (listing 3).

#figure(
  kind: raw,
  caption: [Pomiar faz połączenia HTTPS i weryfikacja znacznika WP Rocket (`src/suites/backend-probe.js`)],
  ```js
  const req = https.get(targetUrl, { agent: false, headers: { 'Accept-Encoding': 'gzip' } }, (res) => {
    timing.ttfb = elapsed();
    const parts = [];
    res.on('data', (chunk) => parts.push(chunk));
    res.on('end', () => {
      const raw = Buffer.concat(parts);
      const enc = String(res.headers['content-encoding'] ?? '').toLowerCase();
      const html = enc === 'gzip' ? zlib.gunzipSync(raw).toString('utf8') : raw.toString('utf8');
      const cacheStamp = /WP Rocket.*?Debug:\s*cached@(\d+)/i.exec(html);
      resolve({ ttfbMs: roundTo(timing.ttfb, 2), wpRocketCached: Boolean(cacheStamp) });
    });
  });
  req.on('socket', (sock) => {
    sock.on('lookup', () => (timing.dns = elapsed()));
    sock.on('connect', () => (timing.tcp = elapsed()));
    sock.on('secureConnect', () => (timing.tls = elapsed()));
  });
  ```
) <lst:probe>

Dla każdej z siedmiu podstron wykonaliśmy po 10 żądań na zwykły adres oraz po 10 żądań z unikalnym parametrem `?nocache=<znacznik>`, który zmusza WordPressa do wygenerowania strony przez PHP i bazę danych. Dodatkowo zbadaliśmy wyszukiwarkę (`/?s=informatyka`) oraz punkt końcowy REST API (`/wp-json/wp/v2/posts?per_page=5`), uzyskując łącznie *160 pomiarów*. Rozkład median oraz krotność spowolnienia po ominięciu pamięci podręcznej pokazuje rysunek 3.

#figure(
  kind: image,
  caption: [Mediana TTFB (skala logarytmiczna) oraz krotność spowolnienia po ominięciu pamięci WP Rocket],
  image("wykresy/ttfb_serwer.svg", width: 99%),
) <rys:ttfb>

Na sześciu podstronach objętych pamięcią podręczną WP Rocket wszystkie 10 na 10 prób trafiło w gotową kopię statyczną HTML. Mediana TTFB wyniosła od *43,0 ms* na stronie rekrutacji (zakres 34,8 do 48,6 ms) do *50,7 ms* na wykazie kadry (zakres 48,6 do 53,8 ms). Na żadnym z tych widoków 95. percentyl nie przekroczył *64,4 ms*. Jest to bardzo dobry wynik, z dużym zapasem spełniający kryterium 600 ms.

== Anomalie buforowania: brak cache na Aktualnościach i koszt generowania Kadry

Zupełnie inaczej zachowują się dwa przypadki wyłamujące się ze schematu. Pierwszym jest podstrona *Aktualności*, na której żadne z dziesięciu żądań pod zwykłym adresem nie zawierało znacznika pamięci WP Rocket (`0/10`). Jej mediana TTFB wyniosła *674,7 ms* (min. 484,8 ms, max. 851,2 ms, 95. percentyl: 808,5 ms), czyli praktycznie identycznie jak w serii z parametrem `?nocache=` (mediana *676,4 ms*, krotność `x1,0`). Oznacza to, że lista wpisów jest z jakiegoś powodu wykluczona z buforowania i przy każdej wizycie obciąża interpreter PHP oraz bazę danych.

Drugim, znacznie poważniejszym przypadkiem jest koszt generowania dynamicznej strony *Kadra i trenerzy*. Po ominięciu pamięci podręcznej WP Rocket czas odpowiedzi rośnie aż *74,8-krotnie*: z *50,7 ms* do mediany *3794,0 ms*, a maksymalna zaobserwowana odpowiedź sięgnęła *4838,4 ms* (95. percentyl: *4746,8 ms*). Na pięciu pozostałych podstronach pominięcie cache powoduje wzrost od *14,4 razy* (rekrutacja: 617,5 ms) do *21,5 razy* (katalog kierunków A-Z: 990,1 ms, max. 1187,2 ms). Dwa celowo dynamiczne punkty końcowe mieszczą się w zbliżonych granicach: wyszukiwarka odpowiadała z medianą *677,5 ms* (p95: 816,3 ms), a REST API w *616,6 ms* (p95: 892,3 ms).

Warto odnotować jeszcze jedną obserwację z serii niebuforowanych oraz z Aktualności: część żądań otrzymywała tymczasowe przekierowanie HTTP 302 trwające od 460 do 614 ms. Pokazuje to, że wygasanie pamięci podręcznej lub masowe aktualizacje treści mogą narażać użytkowników na wielosekundowe oczekiwanie na sam początek odpowiedzi HTML.

== Rola pamięci podręcznej przeglądarki przy ponownych odwiedzinach

Osobno zbadaliśmy wpływ pamięci podręcznej po stronie przeglądarki (scenariusze *Smartfon LTE (powrót)* oraz *Komputer (powrót)*). Przy powrocie na sześć podstron obsługiwanych przez WP Rocket przeglądarka nie musiała pobierać żadnych dodatkowych danych z sieci (`0 KB` transferu w profilu mobilnym LTE), co przełożyło się na czas LCP od *0,83 s* (strona główna) do *1,75 s* (katalog kierunków A-Z) oraz oceny *96 do 100 pkt*. Na komputerze przy powrocie wszystkie siedem podstron osiąga *99 do 100 pkt* (LCP poniżej 0,27 s). Jedynym wyjątkiem w scenariuszu mobilnego powrotu pozostają niebuforowane *Aktualności*, które za każdym razem wymuszają ponowne pobranie *106 KB* danych i oczekiwanie ok. 643 ms na serwer.

// ==================== 5. CORE WEB VITALS ====================
= Analiza szybkości renderowania i struktury zasobów (Core Web Vitals)

== Porównanie wyników w scenariuszach mobilnych i stacjonarnych

Zbiorczy przegląd wszystkich 56 kombinacji pomiarowych Lighthouse (7 podstron x 8 scenariuszy) przedstawia mapa ciepła na rysunku 4. Komórki oznaczone kolorem zielonym spełniają kryterium dobrego czasu LCP (<= 2,5 s), natomiast odcienie czerwieni wskazują przekroczenie progu krytycznego (4,0 s).

#figure(
  kind: image,
  caption: [Mapa ciepła mediany LCP oraz oceny Lighthouse we wszystkich 56 wariantach pomiarowych],
  image("wykresy/mapa_ciepla_lcp.svg", width: 99%),
) <rys:mapa>

Na urządzeniach mobilnych w bazowym scenariuszu *Smartfon LTE* żadna z badanych podstron nie spełnia progu dobrego LCP ani oceny 90 pkt. Uzyskane mediany LCP mieszczą się w przedziale od *4,23 s* (opis kierunku) do *11,04 s* (katalog kierunków A-Z), a oceny ogólne wynoszą od *63 do 75 pkt*. W trudniejszym scenariuszu *Smartfon 3G* czasy LCP wydłużają się ponad dwukrotnie i sięgają od *9,77 s* (dział Informatyka) do *25,08 s* (kadra).

Na komputerach obraz jest znacznie lepszy. W scenariuszu *Komputer (10 Mb/s)* cztery podstrony (`strona-glowna`, `katalog-kierunkow`, `dzial-informatyka`, `opis-kierunku`) osiągają *93 do 95 pkt* przy LCP poniżej 1,5 s. Pozostałe trzy odstają: *Rekrutacja* notuje 87 pkt (LCP 2,14 s), *Kadra i trenerzy* 82 pkt (LCP 2,66 s), a niebuforowane *Aktualności* 78 pkt (LCP 2,95 s). W scenariuszu *Komputer (pełne łącze)* bez sztucznego ograniczania przepustowości sześć podstron uzyskuje *99 do 100 pkt* (LCP 0,18 do 0,34 s), podczas gdy *Aktualności* zatrzymują się na *74 pkt* przy LCP *3,96 s*. Jest to wyraźny dowód, że na szybkim łączu jedyną poważną przeszkodą dla Aktualności jest brak buforowania po stronie serwera.

Aby ułatwić zestawienie wszystkich warstw badania w jednym miejscu, tabela 3 prezentuje przekrojowe wyniki dla siedmiu badanych podstron.

#pagebreak()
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

Powtarzalność wyników między trzema seriami w każdym wariancie była wysoka. Wyjątek stanowiły pojedyncze przebiegi z wyraźnie wyższym TTFB (np. jedna z serii mobilnych na stronie kadry z czasem 4012 ms oraz jedna z serii na opisie kierunku 3G z czasem 3224 ms), co potwierdza celowość posługiwania się medianą. Pozostałe metryki Core Web Vitals prezentują się następująco:

- *FCP (First Contentful Paint)* na smartfonie LTE wynosi od *3,04 s* do *3,45 s* na wszystkich siedmiu podstronach, przekraczając próg krytyczny 3,0 s.
- *Speed Index* mieści się na telefonach w przedziale *3,65 do 5,87 s* (najwyższe wartości na kadrze, aktualnościach i rekrutacji).
- *TBT (Total Blocking Time)* jest bardzo niski: *0 ms* na komputerze oraz *3 do 65 ms* na smartfonie LTE, więc wykonywanie skryptów JS nie blokuje zauważalnie wątku głównego.
- *CLS (Cumulative Layout Shift)* pozostaje w normie w scenariuszach bazowych (<= 0,07), choć w pojedynczej serii komputerowej strony głównej sięgnął 0,109, a przy powrocie na opis kierunku (smartfon LTE) wyniósł 0,114.

== Anatomia opóźnień pierwszego ekranu (fazy LCP)

Sama wartość LCP mówi tylko, *ile* czasu czeka użytkownik, ale nie wyjaśnia *dlaczego*. Dopiero podział na cztery fazy (TTFB, opóźnienie rozpoczęcia pobierania zasobu, czas pobierania i opóźnienie renderowania) w scenariuszu *Smartfon LTE* (rysunek 5, panel A) wyraźnie rozdziela badane podstrony na trzy grupy:

+ *Podstrony zdominowane przez ciężkie tła i zdjęcia otwierające.* Na stronie *Rekrutacja* (`div.full-bg`) samo pobieranie obrazu tła zajmuje *4,31 s*, a dodatkowe *1,70 s* to opóźnienie startu pobierania i *3,29 s* opóźnienie renderowania (łącznie 10,01 s). Na *Stronie głównej* zdjęcie sekcji otwierającej (`img.border-bottom-left-radius-120`) pobiera się *1,76 s* przy opóźnieniu startu *1,29 s* i renderowania *3,10 s* (łącznie 6,79 s). Na *Kadrze* (`div.full-bg.header_teachers`) przebieg medianowy objął dodatkowo wolny TTFB (4,03 s) i długie opóźnienie pobrania tła (6,33 s).
+ *Podstrony zdominowane przez okno zgód Cookiebot.* Na *Katalogu kierunków A-Z* oraz *Aktualnościach* największym elementem widocznym w obszarze ekranu okazał się blok tekstu `#CybotCookiebotDialogBodyContentText`, czyli treść komunikatu o plikach cookies. Ponieważ baner jest wstrzykiwany dopiero przez zewnętrzny skrypt po załadowaniu dokumentu, faza opóźnienia renderowania osiąga aż *10,42 s* na katalogu A-Z oraz *9,75 s* na aktualnościach (LCP odpowiednio 11,04 s i 10,86 s).
+ *Podstrony o tekstowym elemencie LCP.* Na *Dziale Informatyka* (`div.text-description > p`) oraz *Opisie kierunku* (`div.single_course_header > h1`) nie występuje duża grafika w pierwszym ekranie, więc czasy LCP są najkrótsze w profilu mobilnym: odpowiednio *4,75 s* oraz *4,23 s*.

#figure(
  kind: image,
  caption: [Rozkład czterech faz LCP (panel A) oraz transfer sieciowy zależnie od stanu cache (panel B)],
  image("wykresy/fazy_lcp_cache.svg", width: 99%),
) <rys:fazy>

Panel B rysunku 5 dobrze ilustruje skalę ochrony zapewnianej przez WP Rocket na stronie *Kadra i trenerzy*. Gdy pamięć podręczna serwera oraz leniwe ładowanie obrazów są wyłączone (`Smartfon LTE (bez cache)`), transfer sieciowy na tej jednej podstronie rośnie z *2918 KB* (96 żądań) aż do *15 367 KB (15,0 MB)* oraz *352 żądań*. Wyraźny wzrost następuje także na stronie głównej (z 1974 KB do 5177 KB) oraz na katalogu kierunków A-Z (z 1610 KB do 3999 KB).

== Gospodarka multimediami, skrypty JS, drzewo DOM i bilans SLA

Analiza pełnych archiwów HAR zapisanych po przewinięciu każdej podstrony do końca (rysunek 6) pokazuje trzy powtarzalne słabości po stronie zasobów frontendowych.

#figure(
  kind: image,
  caption: [Waga zasobów po przewinięciu strony z liczbą żądań (panel A) oraz złożoność drzewa DOM (panel B)],
  image("wykresy/zasoby_dom.svg", width: 99%),
) <rys:zasoby>

Po pierwsze, w całym badanym serwisie *nie znaleźliśmy żadnego obrazu w nowoczesnym formacie WebP ani AVIF* (`0 KB`). Cały ruch graficzny przypada na tradycyjne pliki PNG i JPEG: od 378 KB na Aktualnościach do 3600 KB na stronie głównej i 3123 KB na Kadrze. Audyt `modern-image-formats` szacuje, że sama konwersja do WebP lub AVIF zmniejszyłaby transfer o *1280 KB* na Kadrze oraz o *1124 KB* na Rekrutacji.

Po drugie, na *Katalogu kierunków A-Z* przeglądarka ładuje *27 przeskalowanych miniatur* (na Dziale Informatyka 13, na stronie głównej 8). Przykładowo zdjęcia o rozdzielczości 1024x683 px są wyświetlane w kartach o wymiarach 310x206 px, czyli mają ponad trzykrotnie większą rozdzielczość liniową (i ponad dziesięciokrotnie większą liczbę pikseli) niż wymaga tego interfejs. Z kolei audyt nieużywanego kodu JavaScript wskazuje od *191 KB* (katalog kierunków) do *316 KB* (opis kierunku) nadmiarowych skryptów ładowanych na pojedynczą odsłonę.

Po trzecie, strona *Kadra i trenerzy* znacznie przekracza zalecaną złożoność dokumentu HTML: zawiera *4128 węzłów DOM* (ponad 2,7 razy więcej od zalecanego limitu 1500) i po przewinięciu wykonuje *258 żądań HTTP*. W automatycznym sprawdzeniu kryteriów SLA (`node src/cli.js sla`) spośród *196 reguł* uzyskano *95 wyników PASS*, *78 ostrzeżeń WARN* oraz *23 przekroczenia krytyczne FAIL*. Wszystkie 23 przekroczenia krytyczne wystąpiły w scenariuszu mobilnym *Smartfon LTE* (LCP, FCP, ocena Performance Score oraz Speed Index).

// ==================== 6. PROBLEMY I REKOMENDACJE ====================
= Zestawienie wykrytych problemów i plan naprawczy

== Priorytetyzacja uchybień

Wszystkie wyniki zgromadzone w rozdziałach 3, 4 i 5 zebraliśmy w jedną priorytetową listę siedmiu uchybień (tabela 4). Priorytet *P1* przypisaliśmy problemom o największym wpływie na wydajność, stabilność lub spójność techniczną serwisu, *P2* działaniom istotnym w drugiej kolejności wdrożeniowej, a *P3* poprawkom dostępności i wygody obsługi.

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

== Wytyczne wdrożeniowe dla administratorów serwisu

Prace naprawcze najlepiej podzielić na dwa krótkie etapy. W pierwszym należy wdrożyć szybkie zmiany konfiguracyjne, które nie wymagają przebudowy layoutu (`U-1`, `U-2`, `U-6`):

+ *Poprawa ścieżek ikon i wyłączenie front-endowego `WP-Cron` (`U-1`).* W szablonie stopki/nagłówka uzupełnić schemat `https://` w adresach `Vector.png`, `Vector1.png` oraz `Instagram_Glyph_White-1.png`. W pliku `wp-config.php` dodać wpis `define('DISABLE_WP_CRON', true);`, a na serwerze uruchomić zadanie systemowe `cron` wywołujące `wp-cron.php` co 10–15 minut.
+ *Włączenie buforowania dla Aktualności (`U-2`).* W ustawieniach WP Rocket przejrzeć listę adresów wykluczonych z pamięci podręcznej (*Never Cache URLs*) i usunąć regułę obejmującą `/aktualnosci/`. Po włączeniu cache TTFB powinno spaść z 674,7 ms poniżej 60 ms.
+ *Ustawienie nagłówków bezpieczeństwa w Apache (`U-6`).* Konfigurację można dodać bezpiecznie w pliku `.htaccess` lub w bloku `VirtualHost` (listing 4). Politykę `Content-Security-Policy` zaleca się wdrożyć najpierw w trybie `Report-Only`, aby nie zablokować skryptów Toolset, Cookiebot lub analityki.

#figure(
  kind: raw,
  caption: [Przykładowa konfiguracja nagłówków bezpieczeństwa dla serwera Apache (`.htaccess`)],
  ```apache
  <IfModule mod_headers.c>
    Header always set Strict-Transport-Security "max-age=31536000; includeSubDomains"
    Header always set X-Content-Type-Options "nosniff"
    Header always set X-Frame-Options "SAMEORIGIN"
    Header always set Referrer-Policy "strict-origin-when-cross-origin"
    Header always set Permissions-Policy "camera=(), microphone=(), geolocation=()"
    Header always set Content-Security-Policy-Report-Only "default-src 'self' https:; img-src 'self' https: data:;"
  </IfModule>
  ```
) <lst:apache>

Drugi etap obejmuje poprawę doświadczenia na telefonach oraz zgodności z WCAG 2.1 (`U-3`, `U-4`, `U-5`, `U-7`):

- *Podział wykazu kadry (`U-3`).* Zamiast renderować wszystkie osoby w jednym dokumencie HTML (4128 węzłów DOM), warto podzielić listę według liter lub wydziałów albo zastosować paginację po 24–30 kart na stronę.
- *Nowoczesne formaty i responsywne miniatury (`U-4`).* Skonfigurować wtyczkę lub regułę po stronie serwera generującą pliki WebP/AVIF dla nowo dodawanych i istniejących zdjęć oraz zarejestrować rozmiar miniatury zbliżony do `320x215 px` dla kart w katalogu kierunków A-Z.
- *Odciążenie banera zgód i redukcja JS (`U-5`).* Zmniejszyć pole tekstowe okna Cookiebot (lub przejść na kompaktowy pasek dolny, który nie staje się największym elementem LCP) oraz ograniczyć ładowanie nieużywanych wtyczek na stronach, które z nich nie korzystają.
- *Poprawki dostępności cyfrowej (`U-7`).* Uzupełnić puste atrybuty `alt`, dodać etykiety `aria-label` przyciskom ikonowym i filtrom `<select>`, podnieść kontrast napisów na tłach graficznych oraz zweryfikować otwieranie mobilnego menu na rzeczywistych smartfonach.

// ==================== 7. ZAKOŃCZENIE ====================
= Zakończenie

Przeprowadzone badania pozwoliły odpowiedzieć na wszystkie cztery pytania badawcze sformułowane we wstępie:

+ *Czas odpowiedzi serwera.* W domyślnej konfiguracji sześć z siedmiu podstron spełnia kryterium TTFB <= 600 ms (43,0–50,7 ms), jednak dzieje się to wyłącznie dzięki pamięci WP Rocket. Podstrona Aktualności nie jest buforowana (`0/10` trafień, 674,7 ms), a po ominięciu cache każda podstrona przekracza próg 600 ms (wykaz kadry zwalnia niemal 75-krotnie do 3794 ms).
+ *Przyczyny długiego LCP na telefonach.* Główną barierą nie jest blokowanie wątku głównego przez JavaScript (TBT wynosi 3–65 ms, a INP w testach interakcji 17,0–35,7 ms), lecz brak nowoczesnych formatów graficznych WebP/AVIF, ciężkie zdjęcia tła oraz opóźnione renderowanie dużego okna zgód Cookiebot na dwóch podstronach.
+ *Działanie funkcji i bezpieczeństwo.* Filtrowanie AJAX katalogu, wyszukiwarka oraz rozwijany program kierunku działają poprawnie. Wykryto jednak trzy błędne odwołania HTTP 404 na każdej podstronie, wywoływanie `doing_wp_cron` w ruchu użytkowników, problem z pierwszym kliknięciem menu mobilnego w teście `TF-1` oraz brak wszystkich sześciu sprawdzanych nagłówków bezpieczeństwa HTTP.
+ *Dostępność i SEO.* Portal osiąga średnio *96,0 pkt* w dobrych praktykach i *88,0 pkt* w SEO, ale w kategorii dostępności WCAG 2.1 notuje *85,9 pkt* (zakres 83–89 pkt) z powodu powtarzalnych braków opisów alternatywnych, kontrastu i etykiet elementów sterujących.

Ograniczeniem przeprowadzonego badania jest wykonanie pomiarów z jednej maszyny i w jednym oknie czasowym, przy symulowanych profilach sieciowych w Lighthouse. Nie mieliśmy też dostępu do rzeczywistych danych terenowych Chrome UX Report (brak klucza API) ani nie testowaliśmy zachowania serwera pod równoczesnym obciążeniem wielu użytkowników.

Przygotowany pakiet `src/cli.js` pozwala w prosty sposób powtórzyć całą serię pomiarów po wdrożeniu opisanych poprawek i obiektywnie porównać wyniki z poziomem bazowym zapisanym w tym raporcie.

// ==================== ZAŁĄCZNIK 1 ====================
#heading(numbering: none, outlined: true)[Załącznik 1. Szczegółowe wyniki pomiarów Lighthouse]

W tabeli 5 zestawiliśmy mediany z trzech niezależnych przebiegów dla wszystkich siedmiu badanych podstron, pogrupowane według podstrony (łącznie 56 wariantów pomiarowych i 168 raportów JSON). Czasy podano w milisekundach, a transfer sieciowy w kilobajtach.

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
    (table.cell(colspan: 10, fill: rgb("#F2F2F2"), align: left)[#text(size: 9.2pt, weight: "bold")[#vtitle]]),
    ..rows.map(r => (
      text(size: 8.9pt)[#prof-names.at(r.at(0), default: r.at(0))],
      text(size: 8.9pt)[#r.at(3)],
      text(size: 8.9pt)[#r.at(4)],
      text(size: 8.9pt)[#r.at(5)],
      text(size: 8.9pt)[#r.at(6)],
      text(size: 8.9pt)[#r.at(7).replace(".", ",")],
      text(size: 8.9pt)[#r.at(8)],
      text(size: 8.9pt)[#r.at(9)],
      text(size: 8.9pt)[#r.at(10)],
      text(size: 8.9pt)[#r.at(11)],
    )).flatten()
  )
}).flatten()

#figure(
  kind: table,
  caption: [Medianowe wartości metryk Lighthouse pogrupowane według podstron],
  table(
    columns: (28%, 8%, 7.5%, 8%, 6.5%, 8.5%, 8%, 8%, 9%, 8.5%),
    align: (left, right, right, right, right, right, right, right, right, right),
    inset: (x: 4.5pt, y: 4.2pt),
    table.header(
      [*Scenariusz pomiarowy*], [*Score*], [*FCP*], [*LCP*], [*TBT*], [*CLS*], [*SI*], [*TTFB*], [*KB*], [*Żąd.*],
    ),
    ..grouped-rows
  )
) <tab:zalacznik>

// ==================== SPISY ====================
#pagebreak()
#outline(title: text(size: 14pt, weight: "bold")[Spis rysunków], target: figure.where(kind: image))
#v(0.75cm)
#outline(title: text(size: 14pt, weight: "bold")[Spis tabel], target: figure.where(kind: table))
#v(0.75cm)
#outline(title: text(size: 14pt, weight: "bold")[Spis listingów], target: figure.where(kind: raw))

// ==================== BIBLIOGRAFIA ====================
#pagebreak()
#heading(numbering: none)[Bibliografia]
#set par(first-line-indent: 0pt, hanging-indent: 1.8em, leading: 0.78em, spacing: 0.85em)

[1] Google web.dev, *Web Vitals*, https://web.dev/articles/vitals (dostęp: 19.12.2026).

[2] Google web.dev, *Interaction to Next Paint (INP)*, https://web.dev/articles/inp (dostęp: 19.12.2026).

[3] Google web.dev, *Optimize Largest Contentful Paint*, https://web.dev/articles/optimize-lcp (dostęp: 19.12.2026).

[4] Google web.dev, *Time to First Byte (TTFB)*, https://web.dev/articles/ttfb (dostęp: 19.12.2026).

[5] Chrome for Developers, *Lighthouse performance scoring*, https://developer.chrome.com/docs/lighthouse/performance/performance-scoring (dostęp: 19.12.2026).

[6] W3C, *Web Content Accessibility Guidelines (WCAG) 2.1*, https://www.w3.org/TR/WCAG21/ (dostęp: 19.12.2026).

[7] OWASP Foundation, *OWASP Secure Headers Project*, https://owasp.org/www-project-secure-headers/ (dostęp: 19.12.2026).

[8] GoogleChrome, *Lighthouse User Flows*, https://github.com/GoogleChrome/lighthouse/blob/main/docs/user-flows.md (dostęp: 19.12.2026).

[9] GoogleChrome, *Network and CPU Throttling in Lighthouse*, https://github.com/GoogleChrome/lighthouse/blob/main/docs/throttling.md (dostęp: 19.12.2026).

[10] WP Media, *WP Rocket Documentation*, https://docs.wp-rocket.me/ (dostęp: 19.12.2026).

[11] Puppeteer Team, *Puppeteer API Documentation*, https://pptr.dev/ (dostęp: 19.12.2026).

[12] WordPress Developer Resources, *Cron (WP-Cron)*, https://developer.wordpress.org/plugins/cron/ (dostęp: 19.12.2026).

[13] R. Fielding, M. Nottingham, J. Reschke, *HTTP Caching*, RFC 9111, IETF, 2022.

[14] M. Thomson, C. Benfield, *HTTP/2*, RFC 9113, IETF, 2022.
