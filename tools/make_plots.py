import csv
import json
from pathlib import Path
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch
from matplotlib.colors import LinearSegmentedColormap

ROOT = Path(__file__).resolve().parent.parent
DANE = ROOT / "dane"
WYKRESY = ROOT / "raport" / "wykresy"
CSV_DIR = ROOT / "raport" / "dane-wykresow"
WYKRESY.mkdir(parents=True, exist_ok=True)
CSV_DIR.mkdir(parents=True, exist_ok=True)

# Spokojna akademicka paleta (czerń/grafit/bordo + zgaszona zieleń/bursztyn)
CHARCOAL = "#222222"
CRIMSON = "#A61C2B"
SLATE = "#5C6773"
TEAL = "#2A7269"
AMBER = "#B87314"
LIGHT_BG = "#F6F6F6"

plt.rcParams.update({
    "font.family": "DejaVu Sans",
    "font.size": 8.4,
    "axes.edgecolor": "#B0B7BF",
    "axes.linewidth": 0.75,
    "svg.fonttype": "none",
})

VIEWS = [
    ("strona-glowna", "Strona główna"),
    ("katalog-kierunkow", "Katalog A-Z"),
    ("dzial-informatyka", "Dział Informatyka"),
    ("opis-kierunku", "Opis kierunku"),
    ("kadra", "Kadra"),
    ("aktualnosci", "Aktualności"),
    ("rekrutacja", "Rekrutacja"),
]
LABELS = [l for _, l in VIEWS]
IDS = [i for i, _ in VIEWS]


def load_json(rel):
    with open(DANE / rel, "r", encoding="utf-8") as f:
        return json.load(f)


def write_csv(name, headers, rows):
    with open(CSV_DIR / name, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(headers)
        w.writerows(rows)


def plot_1_architecture():
    fig, ax = plt.subplots(figsize=(8.6, 3.2))
    ax.set_xlim(0, 100)
    ax.set_ylim(0, 38)
    ax.axis("off")

    def box(x, y, w, h, title, desc, fc, ec, tc=CHARCOAL, title_size=7.4):
        ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.3,rounding_size=0.9",
                                    facecolor=fc, edgecolor=ec, linewidth=0.95))
        ax.text(x + w / 2, y + h * 0.64, title, ha="center", va="center",
                fontsize=title_size, fontweight="bold", color=tc)
        ax.text(x + w / 2, y + h * 0.29, desc, ha="center", va="center",
                fontsize=6.3, color="#3A3A3A" if tc == CHARCOAL else "#E5E5E5")

    box(3, 14, 17, 10.5, "src/settings.js", "7 podstron, 8 scenariuszy\nprogi oceny SLA", LIGHT_BG, "#666666")
    box(23, 14, 14, 10.5, "src/cli.js", "dyspozytor\nmodułów testowych", CHARCOAL, CHARCOAL, tc="white")

    suites = [
        ("backend-probe.js", "pomiar TTFB i cache", 30.2),
        ("cwv-benchmark.js", "Lighthouse 7x8x3", 24.8),
        ("network-inspector.js", "HAR, HTTP/2, DOM", 19.4),
        ("functional-e2e.js", "testy TF-1..TF-6, INP", 14.0),
        ("wcag-seo-check.js", "WCAG, BP, SEO", 8.6),
        ("sla-verifier.js", "bilans kryteriów", 3.2),
    ]
    for name, sub, y in suites:
        box(42, y, 22, 4.2, name, sub, "#FFFFFF", "#7A7A7A", title_size=6.8)

    box(69, 22.4, 28, 9.8, "dane/* (JSON, CSV, HAR)", "160 żądań TTFB, 168 raportów LH\n7 plików HAR, 6 testów E2E", LIGHT_BG, "#555555")
    box(69, 12.0, 28, 7.2, "tools/make_plots.py", "wykresy wektorowe SVG\ni dane pomocnicze CSV", LIGHT_BG, "#7A7A7A")
    box(69, 3.2, 28, 6.2, "raport/main.typ -> PDF", "Typst + szablon WSIiZ", "#FBF4F5", CRIMSON)

    akw = dict(arrowstyle="-|>", color="#555555", lw=0.85, mutation_scale=8)
    ax.annotate("", xy=(22.7, 19.2), xytext=(20.3, 19.2), arrowprops=akw)
    for _, _, y in suites:
        ax.annotate("", xy=(41.7, y + 2.1), xytext=(37.3, 19.2),
                    arrowprops=dict(arrowstyle="-|>", color="#7A7A7A", lw=0.7, mutation_scale=6))
        ax.annotate("", xy=(68.7, 27.3 if y >= 19 else (25.8 if y >= 13 else 24.8)), xytext=(64.3, y + 2.1),
                    arrowprops=dict(arrowstyle="-|>", color="#7A7A7A", lw=0.7, mutation_scale=6))
    ax.annotate("", xy=(83, 19.5), xytext=(83, 22.1), arrowprops=akw)
    ax.annotate("", xy=(83, 9.7), xytext=(83, 11.7), arrowprops=akw)

    ax.text(50, 36.1, "Przepływ danych w narzędziu pomiarowym",
            ha="center", va="center", fontsize=9.2, fontweight="bold", color=CHARCOAL)
    fig.savefig(WYKRESY / "schemat_narzedzia.svg", format="svg", bbox_inches="tight", pad_inches=0.08)
    plt.close(fig)


def plot_2_quality(qual):
    fig, ax = plt.subplots(figsize=(8.4, 3.55))
    y = np.arange(len(VIEWS))[::-1]
    cats = [
        ("performance", "Wydajność (komputer)", CHARCOAL, 0.24),
        ("accessibility", "Dostępność (WCAG 2.1)", CRIMSON, 0.08),
        ("bestPractices", "Dobre praktyki", TEAL, -0.08),
        ("seo", "SEO", AMBER, -0.24),
    ]
    csv_rows = []
    for ck, cl, col, off in cats:
        vals = [qual["pages"][pid][ck] for pid in IDS]
        ys = y + off
        for yi, v in zip(ys, vals):
            ax.plot([70, v], [yi, yi], color=col, lw=1.2, alpha=0.5)
        ax.scatter(vals, ys, color=col, s=36, zorder=4, label=cl)
    for pid in IDS:
        q = qual["pages"][pid]
        csv_rows.append([pid, q["performance"], q["accessibility"], q["bestPractices"], q["seo"]])

    ax.axvline(90, color=CHARCOAL, ls="--", lw=0.95, zorder=2, label="Próg docelowy (90 pkt)")
    ax.set_yticks(y)
    ax.set_yticklabels(LABELS, fontsize=8.4)
    ax.set_xlim(70, 102)
    ax.set_xlabel("Ocena audytu Lighthouse [0-100 pkt] (profil komputerowy)", fontsize=8.4)
    ax.set_title("Porównanie ocen dostępności, dobrych praktyk, SEO i wydajności",
                 fontsize=9.2, fontweight="bold", color=CHARCOAL, pad=9)
    ax.xaxis.grid(True, alpha=0.25, color="#94A3B8")
    ax.set_axisbelow(True)
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    ax.legend(loc="upper center", bbox_to_anchor=(0.48, -0.22), ncol=5, frameon=False, fontsize=7.1)

    write_csv("jakosc_audyt.csv", ["widok", "wydajnosc", "wcag", "dobre_praktyki", "seo"], csv_rows)
    fig.savefig(WYKRESY / "oceny_jakosci.svg", format="svg", bbox_inches="tight", pad_inches=0.1)
    plt.close(fig)


def plot_3_ttfb(ttfb_sum):
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(8.8, 4.0), gridspec_kw={"width_ratios": [1.45, 1]})
    x = np.arange(len(VIEWS))
    w = 0.34

    normal_meds = [ttfb_sum["pages"][pid]["normal"]["ttfb"]["median"] for pid in IDS]
    nocache_meds = [ttfb_sum["pages"][pid]["nocache"]["ttfb"]["median"] for pid in IDS]
    ratios = [ttfb_sum["pages"][pid]["ratioNocacheToNormal"] for pid in IDS]

    ax1.bar(x - w / 2, normal_meds, width=w, color=CHARCOAL, label="Adres domyślny")
    ax1.bar(x + w / 2, nocache_meds, width=w, color=CRIMSON, label="Bez pamięci WP Rocket")
    ax1.set_yscale("log")
    ax1.set_ylim(20, 8200)
    ax1.axhline(600, color=AMBER, ls="--", lw=1.0, label="Próg 600 ms")
    ax1.set_xticks(x)
    ax1.set_xticklabels(LABELS, rotation=24, ha="right", fontsize=7.6)
    ax1.set_ylabel("Mediana TTFB [ms] (skala logarytmiczna)", fontsize=8.2)
    ax1.set_title("A. Czas TTFB z cache i bez cache", fontsize=9.1, fontweight="bold", color=CHARCOAL, pad=8)
    ax1.yaxis.grid(True, which="major", alpha=0.25, color="#94A3B8")
    ax1.set_axisbelow(True)
    ax1.spines["top"].set_visible(False)
    ax1.spines["right"].set_visible(False)
    ax1.legend(fontsize=7.0, loc="upper left", frameon=True, facecolor="white", edgecolor="#E2E8F0")

    for xi, v in zip(x - w / 2, normal_meds):
        ax1.text(xi, v * 1.12, f"{v:.0f}", ha="center", va="bottom", fontsize=6.4, color=CHARCOAL, fontweight="bold")
    for xi, v in zip(x + w / 2, nocache_meds):
        ax1.text(xi, v * 1.10, f"{v:.0f}", ha="center", va="bottom", fontsize=6.4, color=CRIMSON, fontweight="bold")

    bar_colors = [TEAL if r <= 2 else (CRIMSON if r >= 50 else SLATE) for r in ratios]
    bars = ax2.barh(x[::-1], ratios, height=0.58, color=bar_colors)
    ax2.set_yticks(x[::-1])
    ax2.set_yticklabels(LABELS, fontsize=7.7)
    ax2.set_xlim(0, 92)
    ax2.set_xlabel("Krotność wydłużenia czasu odpowiedzi", fontsize=8.1)
    ax2.set_title("B. Skutek pominięcia WP Rocket", fontsize=9.1, fontweight="bold", color=CHARCOAL, pad=8)
    ax2.xaxis.grid(True, alpha=0.25, color="#94A3B8")
    ax2.set_axisbelow(True)
    ax2.spines["top"].set_visible(False)
    ax2.spines["right"].set_visible(False)
    for b, r in zip(bars, ratios):
        ax2.text(r + 1.5, b.get_y() + b.get_height() / 2, f"x{r:.1f}".replace(".", ","),
                 va="center", ha="left", fontsize=7.2, fontweight="bold", color=CHARCOAL)

    write_csv("serwer_ttfb.csv", ["widok", "ttfb_domyslny_ms", "ttfb_bez_cache_ms", "krotnosc"],
              [[pid, normal_meds[i], nocache_meds[i], ratios[i]] for i, pid in enumerate(IDS)])
    fig.tight_layout(w_pad=1.8)
    fig.savefig(WYKRESY / "ttfb_serwer.svg", format="svg", bbox_inches="tight", pad_inches=0.1)
    plt.close(fig)


def plot_4_heatmap(cwv):
    profs = [
        ("3g-zimny", "Smartfon\n3G"),
        ("lte-zimny", "Smartfon\nLTE"),
        ("lte-bez-cache", "LTE\n(bez cache)"),
        ("lte-powrot", "LTE\n(powrót)"),
        ("pc-bez-cache", "Komputer\n(bez cache)"),
        ("pc-zimny", "Komputer\n10 Mb/s"),
        ("pc-powrot", "Komputer\n(powrót)"),
        ("pc-pelny", "Komputer\npełne łącze"),
    ]
    mat = np.zeros((len(VIEWS), len(profs)))
    scores = np.zeros((len(VIEWS), len(profs)))
    csv_rows = []
    for ri, (pid, _) in enumerate(VIEWS):
        for ci, (pk, _) in enumerate(profs):
            s = cwv["profiles"][pk][pid]["stats"]
            lcp_s = s["lcp"]["median"] / 1000.0
            sc = s["score"]["median"]
            mat[ri, ci] = lcp_s
            scores[ri, ci] = sc
            csv_rows.append([pid, pk, f"{lcp_s:.2f}", int(sc)])

    cmap = LinearSegmentedColormap.from_list("acad_cwv", ["#2A7269", "#789E4A", "#D9A441", "#C0483A", "#7A1D24"])
    fig, ax = plt.subplots(figsize=(8.8, 4.3))
    im = ax.imshow(np.log1p(mat), cmap=cmap, aspect="auto", vmin=np.log1p(0.2), vmax=np.log1p(22))

    for r in range(len(VIEWS)):
        for c in range(len(profs)):
            lcp_s = mat[r, c]
            sc = int(scores[r, c])
            txt_col = "white" if (lcp_s >= 4.0 or lcp_s <= 0.65) else CHARCOAL
            ax.text(c, r, f"{lcp_s:.1f} s\n({sc} pkt)".replace(".", ","),
                    ha="center", va="center", fontsize=6.9, fontweight="bold", color=txt_col)

    ax.set_xticks(range(len(profs)))
    ax.set_xticklabels([p[1] for p in profs], fontsize=7.4, color=CHARCOAL)
    ax.set_yticks(range(len(VIEWS)))
    ax.set_yticklabels(LABELS, fontsize=8.2, color=CHARCOAL)
    ax.set_title("Mediana LCP [s] oraz ocena Lighthouse [pkt] w 56 wariantach pomiarowych",
                 fontsize=9.2, fontweight="bold", color=CHARCOAL, pad=10)

    ax.set_xticks(np.arange(-0.5, len(profs), 1), minor=True)
    ax.set_yticks(np.arange(-0.5, len(VIEWS), 1), minor=True)
    ax.grid(which="minor", color="white", linestyle="-", linewidth=1.6)
    ax.tick_params(which="minor", bottom=False, left=False)

    cbar = fig.colorbar(im, ax=ax, fraction=0.028, pad=0.02)
    ticks_s = [0.2, 1.0, 2.5, 5.0, 10.0, 20.0]
    cbar.set_ticks([np.log1p(t) for t in ticks_s])
    cbar.set_ticklabels([f"{t:g} s".replace(".", ",") for t in ticks_s])
    cbar.set_label("Mediana LCP (skala nieliniowa)", fontsize=7.8)

    write_csv("mapa_lcp.csv", ["widok", "scenariusz", "lcp_s", "ocena"], csv_rows)
    fig.savefig(WYKRESY / "mapa_ciepla_lcp.svg", format="svg", bbox_inches="tight", pad_inches=0.1)
    plt.close(fig)


def plot_5_lcp_and_cache(cwv):
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(8.8, 4.1))
    x = np.arange(len(VIEWS))

    ttfb, delay, load, rend = [], [], [], []
    mb_warm, mb_cold, mb_no = [], [], []
    csv_rows = []
    for pid in IDS:
        ph = cwv["profiles"]["lte-zimny"][pid]["medianMetrics"]["lcpPhases"]
        t = (ph.get("ttfb") or 0) / 1000.0
        d = (ph.get("loadDelay") or 0) / 1000.0
        l = (ph.get("loadTime") or 0) / 1000.0
        r = (ph.get("renderDelay") or 0) / 1000.0
        ttfb.append(t); delay.append(d); load.append(l); rend.append(r)

        w_mb = cwv["profiles"]["lte-powrot"][pid]["stats"]["totalBytes"]["median"] / (1024 * 1024)
        c_mb = cwv["profiles"]["lte-zimny"][pid]["stats"]["totalBytes"]["median"] / (1024 * 1024)
        n_mb = cwv["profiles"]["lte-bez-cache"][pid]["stats"]["totalBytes"]["median"] / (1024 * 1024)
        mb_warm.append(w_mb); mb_cold.append(c_mb); mb_no.append(n_mb)
        csv_rows.append([pid, f"{t:.3f}", f"{d:.3f}", f"{l:.3f}", f"{r:.3f}",
                         f"{w_mb:.3f}", f"{c_mb:.3f}", f"{n_mb:.3f}"])

    w = 0.56
    ax1.bar(x, ttfb, width=w, color=CHARCOAL, label="TTFB")
    b1 = np.array(ttfb)
    ax1.bar(x, delay, bottom=b1, width=w, color=SLATE, label="Opóźnienie pobrania")
    b2 = b1 + np.array(delay)
    ax1.bar(x, load, bottom=b2, width=w, color=TEAL, label="Pobieranie zasobu")
    b3 = b2 + np.array(load)
    ax1.bar(x, rend, bottom=b3, width=w, color=CRIMSON, label="Opóźnienie renderowania")
    ax1.axhline(2.5, color=CHARCOAL, ls="--", lw=0.85)
    ax1.set_xticks(x)
    ax1.set_xticklabels(LABELS, rotation=24, ha="right", fontsize=7.5)
    ax1.set_ylabel("Czas [s]", fontsize=8.2)
    ax1.set_title("A. Rozkład faz LCP (Smartfon LTE)", fontsize=9.0, fontweight="bold", color=CHARCOAL, pad=8)
    ax1.yaxis.grid(True, alpha=0.25, color="#94A3B8")
    ax1.set_axisbelow(True)
    ax1.spines["top"].set_visible(False)
    ax1.spines["right"].set_visible(False)
    ax1.legend(fontsize=6.6, loc="upper left", frameon=True, facecolor="white", edgecolor="#E2E8F0")

    wb = 0.26
    ax2.bar(x - wb, mb_no, width=wb, color=CRIMSON, label="Bez cache serwera")
    ax2.bar(x, mb_cold, width=wb, color=CHARCOAL, label="Pierwsza wizyta")
    ax2.bar(x + wb, mb_warm, width=wb, color=TEAL, label="Powrót (cache przeglądarki)")
    ax2.set_xticks(x)
    ax2.set_xticklabels(LABELS, rotation=24, ha="right", fontsize=7.5)
    ax2.set_ylabel("Transfer sieciowy [MB]", fontsize=8.2)
    ax2.set_title("B. Transfer Smartfon LTE wg stanu cache", fontsize=9.0, fontweight="bold", color=CHARCOAL, pad=8)
    ax2.yaxis.grid(True, alpha=0.25, color="#94A3B8")
    ax2.set_axisbelow(True)
    ax2.spines["top"].set_visible(False)
    ax2.spines["right"].set_visible(False)
    ax2.legend(fontsize=6.6, loc="upper left", frameon=True, facecolor="white", edgecolor="#E2E8F0")

    fac_idx = IDS.index("kadra")
    ax2.text(fac_idx - wb, mb_no[fac_idx] + 0.3, f"{mb_no[fac_idx]:.1f} MB".replace(".", ","),
             ha="center", va="bottom", fontsize=6.6, fontweight="bold", color=CRIMSON)

    write_csv("fazy_lcp_i_cache.csv",
              ["widok", "ttfb_s", "opoznienie_pobrania_s", "pobieranie_s", "renderowanie_s", "mb_powrot", "mb_zimny", "mb_bez_cache"],
              csv_rows)
    fig.tight_layout(w_pad=1.7)
    fig.savefig(WYKRESY / "fazy_lcp_cache.svg", format="svg", bbox_inches="tight", pad_inches=0.1)
    plt.close(fig)


def plot_6_resources_and_dom(http_audit):
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(8.8, 4.05))
    x = np.arange(len(VIEWS))

    img_mb, js_mb, font_mb, other_mb, reqs, doms = [], [], [], [], [], []
    csv_rows = []
    for pid in IDS:
        p = http_audit["pages"][pid]
        tb = p["byTypeBytes"]
        im = tb.get("Image", 0) / (1024 * 1024)
        js = tb.get("Script", 0) / (1024 * 1024)
        fo = tb.get("Font", 0) / (1024 * 1024)
        ot = (tb.get("Document", 0) + tb.get("Stylesheet", 0) + tb.get("XHR", 0) + tb.get("Fetch", 0) + tb.get("Other", 0)) / (1024 * 1024)
        rc = p["requestsAfterScroll"]
        dn = p["dom"]["domNodes"]
        img_mb.append(im); js_mb.append(js); font_mb.append(fo); other_mb.append(ot)
        reqs.append(rc); doms.append(dn)
        csv_rows.append([pid, f"{im:.3f}", f"{js:.3f}", f"{fo:.3f}", f"{ot:.3f}", rc, dn])

    w = 0.56
    ax1.bar(x, img_mb, width=w, color=CHARCOAL, label="Obrazy PNG/JPEG")
    b1 = np.array(img_mb)
    ax1.bar(x, js_mb, bottom=b1, width=w, color=TEAL, label="Skrypty JS")
    b2 = b1 + np.array(js_mb)
    ax1.bar(x, font_mb, bottom=b2, width=w, color=AMBER, label="Czcionki")
    b3 = b2 + np.array(font_mb)
    ax1.bar(x, other_mb, bottom=b3, width=w, color=SLATE, label="HTML, CSS i inne")
    ax1.set_xticks(x)
    ax1.set_xticklabels(LABELS, rotation=24, ha="right", fontsize=7.5)
    ax1.set_ylabel("Transfer po przewinięciu [MB]", fontsize=8.2)
    ax1.set_title("A. Waga zasobów i liczba żądań HTTP", fontsize=9.0, fontweight="bold", color=CHARCOAL, pad=8)
    ax1.yaxis.grid(True, alpha=0.25, color="#94A3B8")
    ax1.set_axisbelow(True)
    ax1.spines["top"].set_visible(False)

    ax1r = ax1.twinx()
    ax1r.plot(x, reqs, color=CRIMSON, marker="o", ms=4.8, lw=1.5, label="Liczba żądań")
    ax1r.set_ylabel("Liczba żądań HTTP", fontsize=8.1, color=CRIMSON)
    ax1r.tick_params(axis="y", labelcolor=CRIMSON)
    ax1r.spines["top"].set_visible(False)
    ax1r.set_ylim(0, max(reqs) * 1.18)

    h1, l1 = ax1.get_legend_handles_labels()
    h2, l2 = ax1r.get_legend_handles_labels()
    ax1.legend(h1 + h2, l1 + l2, fontsize=6.4, loc="upper left", frameon=True, facecolor="white", edgecolor="#E2E8F0")

    ax2.bar(x, doms, width=0.52, color=[CRIMSON if d > 2000 else (AMBER if d > 1500 else CHARCOAL) for d in doms],
            label="Liczba węzłów DOM")
    ax2.axhline(1500, color=CRIMSON, ls="--", lw=0.9, label="Zalecany limit DOM (1500)")
    for xi, d in zip(x, doms):
        ax2.text(xi, d + 100, f"{d}", ha="center", va="bottom", fontsize=7.0, fontweight="bold", color=CHARCOAL)
    ax2.set_xticks(x)
    ax2.set_xticklabels(LABELS, rotation=24, ha="right", fontsize=7.5)
    ax2.set_ylabel("Węzły drzewa DOM", fontsize=8.2)
    ax2.set_ylim(0, max(doms) * 1.2)
    ax2.set_title("B. Złożoność struktury HTML (DOM)", fontsize=9.0, fontweight="bold", color=CHARCOAL, pad=8)
    ax2.yaxis.grid(True, alpha=0.25, color="#94A3B8")
    ax2.set_axisbelow(True)
    ax2.spines["top"].set_visible(False)
    ax2.spines["right"].set_visible(False)
    ax2.legend(fontsize=6.8, loc="upper left", frameon=True, facecolor="white", edgecolor="#E2E8F0")

    write_csv("zasoby_i_dom.csv", ["widok", "obrazy_mb", "js_mb", "czcionki_mb", "inne_mb", "zadania", "wezly_dom"], csv_rows)
    fig.tight_layout(w_pad=1.9)
    fig.savefig(WYKRESY / "zasoby_dom.svg", format="svg", bbox_inches="tight", pad_inches=0.1)
    plt.close(fig)


def main():
    cwv = load_json("lighthouse/cwv-zbiorcze.json")
    ttfb = load_json("ttfb/statystyki-ttfb.json")
    http = load_json("siec-har/inspekcja-http.json")
    qual = load_json("jakosc/audyt-wcag-seo.json")

    plot_1_architecture()
    plot_2_quality(qual)
    plot_3_ttfb(ttfb)
    plot_4_heatmap(cwv)
    plot_5_lcp_and_cache(cwv)
    plot_6_resources_and_dom(http)
    print("Wygenerowano 6 wykresów w raport/wykresy/ oraz 5 plików CSV w raport/dane-wykresow/.")


if __name__ == "__main__":
    main()
