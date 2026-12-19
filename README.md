# Badanie wydajności i jakości serwisu CSP WSIiZ

Projekt zaliczeniowy z przedmiotu **Testowanie i jakość oprogramowania** (WSIiZ w Rzeszowie, kierunek Informatyka, specjalność Technologie internetowe i mobilne).

- **Autorzy:** Konrad Maślanka (69988), Marcin Rzepka (69841)
- **Prowadzący:** dr inż. Leszek Puzio
- **Badany serwis:** `https://podyplomowe.wsiz.edu.pl/` (Centrum Studiów Podyplomowych WSIiZ)
- **Raport PDF (28 stron):** [`raport/Badanie_wydajnosci_CSP_WSIiZ_Maslanka_Rzepka.pdf`](raport/Badanie_wydajnosci_CSP_WSIiZ_Maslanka_Rzepka.pdf)

## Zawartość repozytorium

- `src/cli.js` — wspólny interfejs do uruchamiania modułów badawczych
- `src/settings.js` — lista 7 podstron (`strona-glowna`, `katalog-kierunkow`, `dzial-informatyka`, `opis-kierunku`, `kadra`, `aktualnosci`, `rekrutacja`), 8 scenariuszy sieciowych oraz kryteria SLA
- `src/suites/` — moduły testowe: `backend-probe.js` (TTFB i pamięć WP Rocket), `cwv-benchmark.js` (Lighthouse), `network-inspector.js` (HAR, HTTP/2, DOM, nagłówki), `functional-e2e.js` (testy `TF-1..TF-6`), `wcag-seo-check.js` (WCAG 2.1, dobre praktyki, SEO), `sla-verifier.js` (bilans kryteriów SLA)
- `dane/` — wyniki pomiarów z 19.12.2026 (160 żądań TTFB, 168 raportów Lighthouse, 7 plików HAR, testy E2E i audyt jakości)
- `tools/make_plots.py` — skrypt generujący wykresy SVG (`raport/wykresy/`) oraz dane pomocnicze CSV (`raport/dane-wykresow/`)
- `raport/` — szablon Typst (`szablon.typ`), treść raportu (`main.typ`), oficjalne logo WSIiZ (`zasoby/`), wykresy (`wykresy/`) i gotowy PDF

## Uruchomienie

Wymagany Node.js >= 20 oraz przeglądarka Chrome, Chromium lub Edge.

```bash
npm install

node src/cli.js probe      # pomiar TTFB i sprawdzanie cache WP Rocket
node src/cli.js inspect    # zapis HAR oraz analiza HTTP/2, obrazów, DOM i nagłówków
node src/cli.js wcag       # audyt WCAG 2.1, dobrych praktyk i SEO
node src/cli.js cwv        # macierz Lighthouse (opcjonalnie: --resume, --profiles=...)
node src/cli.js e2e        # testy funkcjonalne TF-1..TF-6
node src/cli.js sla        # podsumowanie kryteriów SLA

python tools/make_plots.py
typst compile --root . raport/main.typ raport/Badanie_wydajnosci_CSP_WSIiZ_Maslanka_Rzepka.pdf
```

## Najważniejsze wnioski

- **HTTP/2** jest aktywny dla wszystkich zasobów własnych serwera (`h2`), a czcionki Google Fonts pobierane są po `h3`.
- **U-1 (P1):** Na każdej badanej podstronie występują 3 błędy HTTP 404 spowodowane brakującym `https://` w adresach ikon (`Vector.png`, `Vector1.png`, `Instagram_Glyph_White-1.png`), co daje ok. 250 KB straty na odsłonę i wywołuje `doing_wp_cron` na froncie.
- **U-2 (P1):** Podstrona `/aktualnosci/` nie trafia do pamięci WP Rocket (`0/10` trafień, mediana TTFB 674,7 ms, 74 pkt nawet na szybkim łączu komputerowym). Pozostałe 6 podstron ma TTFB 43,0–50,7 ms.
- **U-3 (P1):** Wykaz `/kadra-trenerzy/` buduje 4128 węzłów DOM. Bez cache WP Rocket jego TTFB rośnie do 3794 ms (`x74,8`), a transfer mobilny do 15,0 MB (352 żądania).
- **U-4 / U-5 (P2):** Brak formatów WebP/AVIF (`0 KB`), 27 przeskalowanych miniatur w katalogu kierunków A-Z oraz okno zgód Cookiebot jako element LCP na dwóch podstronach (opóźnienie renderowania 9,75–10,42 s w scenariuszu Smartfon LTE).
- **U-6 / U-7 (P2–P3):** Brak 6 badanych nagłówków bezpieczeństwa HTTP (HSTS, CSP, `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`), średni wynik WCAG 85,9 pkt oraz brak zmiany `aria-expanded` przy pierwszym kliknięciu menu mobilnego w teście `TF-1`.
