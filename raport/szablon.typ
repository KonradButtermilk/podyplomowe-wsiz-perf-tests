// Szablon dokumentu akademickiego WSIiZ (klasyczna czarna typografia, tabele booktabs)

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
      row-gutter: 5pt,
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
  set text(font: "Times New Roman", size: 10.5pt, lang: "pl", fill: black)
  set par(justify: true, leading: 0.63em, first-line-indent: 1.2em)
  show raw: set text(font: "Consolas", size: 8.5pt, fill: black)

  // Klasyczne czarne nagłówki w stylu LaTeX
  set heading(numbering: "1.1.")
  show heading.where(level: 1): it => {
    v(18pt, weak: true)
    block(width: 100%, below: 8pt)[
      #text(size: 13.5pt, weight: "bold", fill: black)[#it]
    ]
  }
  show heading.where(level: 2): it => {
    v(12pt, weak: true)
    block(below: 5pt)[
      #text(size: 11.2pt, weight: "bold", fill: black)[#it]
    ]
  }

  // Dopracowany Spis treści w stylu LaTeX (pogrubione rozdziały, wcięte podrozdziały, kropki)
  show outline: set par(first-line-indent: 0pt, leading: 0.55em)
  show outline.entry.where(level: 1): it => {
    if it.element.func() == heading {
      v(8pt, weak: true)
      strong(it)
    } else {
      v(4pt, weak: true)
      it
    }
  }
  show outline.entry.where(level: 2): it => {
    v(2.5pt, weak: true)
    it
  }
  set outline.entry(fill: repeat[. #h(0.15em)])

  // Ciągła numeracja tabel i rysunków (Tabela 1..5, Rysunek 1..6) bez dopisków źródłowych
  show figure.where(kind: table): set block(breakable: true)
  show figure.where(kind: table): set figure(supplement: [Tabela], numbering: "1")
  show figure.where(kind: image): set figure(supplement: [Rysunek], numbering: "1")
  show figure.where(kind: table): set figure.caption(position: top)
  show figure.caption: it => [
    #set text(size: 9.2pt, fill: black)
    #strong[#it.supplement #context it.counter.display(it.numbering).] #it.body
  ]

  // Tabele booktabs: brak pionowych linii, wyraźna górna i dolna krawędź
  set table(
    stroke: (_, y) => (
      top: if y == 0 { 0.9pt + black } else if y == 1 { 0.55pt + black } else { 0.2pt + rgb("#C8C8C8") },
      bottom: 0.2pt + rgb("#C8C8C8"),
      left: none,
      right: none,
    ),
    inset: (x: 6pt, y: 4.5pt),
  )

  doc
}
