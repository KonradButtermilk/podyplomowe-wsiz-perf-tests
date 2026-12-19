// Szablon dokumentu akademickiego WSIiZ (klasyczny skład 12 pt, interlinia 1,5, czarne nagłówki, tabele booktabs)

#let strona-tytulowa(autorzy, tytul, prowadzacy, rok) = {
  set page(paper: "a4", margin: (top: 2.3cm, bottom: 2.3cm, left: 2.5cm, right: 2.5cm), numbering: none)
  align(left)[
    #pad(left: 0.2cm)[
      #image("zasoby/logo-wsiz-kolor.png", width: 10.6cm)
    ]
  ]
  v(2.1cm)
  align(center)[
    #text(size: 13pt, weight: "bold", tracking: 0.3pt)[KOLEGIUM INFORMATYKI STOSOWANEJ]
    #v(0.85cm)
    #grid(
      columns: (auto, auto),
      column-gutter: 14pt,
      row-gutter: 6pt,
      align: (right, left),
      text(size: 10.5pt, weight: "bold")[Kierunek:],
      text(size: 10.5pt, weight: "bold")[INFORMATYKA],
      text(size: 10.5pt, weight: "bold")[Specjalność:],
      text(size: 10.5pt, weight: "bold")[Technologie internetowe i mobilne],
    )
    #v(2.9cm)
    #text(size: 12pt)[#autorzy]
    #v(1.0cm)
    #block(width: 92%)[
      #set par(justify: false, first-line-indent: 0pt, leading: 0.7em)
      #text(size: 15.5pt, weight: "bold", style: "italic")[#tytul]
    ]
    #v(1.15cm)
    #text(size: 11.5pt)[Prowadzący: #h(8pt) #prowadzacy]
  ]
  v(1fr)
  align(center)[
    #text(size: 12pt, weight: "bold")[#rok]
  ]
  v(0.4cm)
}

#let zastosuj-styl(doc) = {
  set document(
    title: "Badanie wydajności, dostępności i jakości technicznej serwisu Centrum Studiów Podyplomowych WSIiZ",
    author: ("Konrad Maślanka", "Marcin Rzepka"),
  )
  // Klasyczny polski skład akademicki: 12 pt, równa interlinia 1,5
  set text(font: "Times New Roman", size: 12pt, lang: "pl", fill: black, hyphenate: true)
  set par(
    justify: true,
    leading: 0.90em,
    spacing: 0.90em,
    first-line-indent: (amount: 1.0cm, all: true),
  )

  // Listy z czytelnym odstępem i bez wcięcia pierwszej linii wewnątrz punktu
  set list(indent: 0.6cm, body-indent: 0.4cm, spacing: 0.75em)
  set enum(indent: 0.6cm, body-indent: 0.4cm, spacing: 0.75em)
  show list: set par(first-line-indent: 0pt, leading: 0.85em, spacing: 0.75em)
  show enum: set par(first-line-indent: 0pt, leading: 0.85em, spacing: 0.75em)

  // Kod w tekście oraz bloki listingów
  show raw: set text(font: "Consolas", size: 9pt, fill: black)
  show raw.where(block: true): it => {
    set par(justify: false, first-line-indent: 0pt, leading: 0.62em, spacing: 0.62em)
    block(
      width: 100%,
      fill: rgb("#F7F7F8"),
      stroke: 0.45pt + rgb("#CCCCCC"),
      inset: 9pt,
      radius: 2pt,
      breakable: true,
    )[#set text(font: "Consolas", size: 8.3pt, fill: black); #it]
  }

  // Klasyczne czarne nagłówki (każdy rozdział główny od nowej strony)
  set heading(numbering: "1.1.")
  show heading.where(level: 1): it => {
    pagebreak(weak: true)
    block(width: 100%, above: 4pt, below: 14pt)[
      #set par(justify: false, first-line-indent: 0pt, leading: 0.65em)
      #text(size: 15pt, weight: "bold", fill: black)[#it]
    ]
  }
  show heading.where(level: 2): it => {
    block(width: 100%, above: 16pt, below: 8pt)[
      #set par(justify: false, first-line-indent: 0pt, leading: 0.65em)
      #text(size: 12.2pt, weight: "bold", fill: black)[#it]
    ]
  }

  // Przestronny, czytelny Spis treści oraz Spisy rysunków, tabel i listingów
  show outline: set par(justify: false, first-line-indent: 0pt, leading: 0.85em, spacing: 0.85em)
  show outline.entry.where(level: 1): it => {
    if it.element.func() == heading {
      v(10pt, weak: true)
      strong(it)
    } else {
      v(7pt, weak: true)
      it
    }
  }
  show outline.entry.where(level: 2): it => {
    v(5pt, weak: true)
    it
  }
  set outline.entry(fill: repeat[. #h(0.18em)])

  // Konfiguracja podpisów tabel, rysunków i listingów (ciągła numeracja, zero justowania w podpisach)
  show figure.where(kind: table): set block(breakable: true)
  show figure.where(kind: table): set figure(supplement: [Tabela], numbering: "1")
  show figure.where(kind: table): set figure.caption(position: top)

  show figure.where(kind: image): set figure(supplement: [Rysunek], numbering: "1")

  show figure.where(kind: raw): set block(breakable: false)
  show figure.where(kind: raw): set figure(supplement: [Listing], numbering: "1")
  show figure.where(kind: raw): set figure.caption(position: top)

  show figure.caption: it => {
    set par(justify: false, first-line-indent: 0pt, leading: 0.68em, spacing: 0.68em)
    set text(size: 9.8pt, fill: black)
    block(above: 6pt, below: 6pt)[
      #strong[#it.supplement #context it.counter.display(it.numbering).] #it.body
    ]
  }

  // Tabele booktabs: brak pionowych linii, brak justowania w komórkach (zero rozciągniętych spacji!)
  show table: set text(size: 9.6pt, fill: black)
  show table.cell: set par(justify: false, first-line-indent: 0pt, leading: 0.65em, spacing: 0.65em)
  set table(
    stroke: (_, y) => (
      top: if y == 0 { 0.9pt + black } else if y == 1 { 0.55pt + black } else { 0.25pt + rgb("#C8C8C8") },
      bottom: 0.25pt + rgb("#C8C8C8"),
      left: none,
      right: none,
    ),
    inset: (x: 5.5pt, y: 5pt),
  )

  doc
}
