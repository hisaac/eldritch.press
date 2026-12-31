#let sheet = sys.inputs.sheet
#let book = json(bytes(sys.inputs.book))
#let pages = int(sys.inputs.pages)
#set document(title: book.title, author: book.author, date: none)
#set page(paper: sheet, flipped: true, margin: 0pt)

// Reserve the cover, its reverse, and at least one blank back page.
#let total = 4 * calc.ceil((pages + 3) / 4)
#let colophon(book) = {
	let (year, month) = book.edition.split("-").map(int)
	let edition = datetime(year: year, month: month, day: 1)
	place(center + bottom, dy: -0.8in, block(width: 72%)[
		#set align(center)
		#set text(size: 10pt)
		#text(15pt, weight: "bold")[Eldritch Press] \
		#text(tracking: 0.1em, book.catalog)

		#text(14pt)[❦]

		#emph(book.title) was first published
		#if "publication" in book {
			[\ in the #book.issue #book.published issue of #emph(book.publication).]
		} else {
			[in #book.published.]
		}

		This edition published by Eldritch Press \
		in #edition.display("[month repr:long] [year]").

		#if "source_url" in book {
			[Text source \
			#text(9pt, ligatures: false, link(book.source_url, book.source_url.replace(regex("^https?://"), "")))]
		}

		Converted from Markdown with Pandoc \
		and typeset in 12-point Libertinus Serif with Typst.

		#text(14pt)[❦]

		Eldritch Press is an independent project by Isaac Halvorson dedicated to making literature in the public domain freely available in beautiful, accessible editions.

		#image("qr-code.svg", width: 22mm, alt: "QR code for https://eldritch.press/")
		#link("https://eldritch.press/")[eldritch.press]
	])
}

#let panel(n) = box(width: 50%, height: 100%)[
	#metadata(n) <panel>
	#if n == 1 {
		if "cover" in sys.inputs {
			pad(0.5in, image(sys.inputs.cover, width: 100%, height: 100%, fit: "contain"))
		} else {
			place(center + horizon, block(width: 80%)[
				#set align(center)
				#text(24pt, weight: "bold", book.title)
				#parbreak()
				#text(14pt, book.author)
			])
		}
	} else if n == 2 and "catalog" in book {
		[#colophon(book) <colophon>]
	} else if n >= 3 and n <= pages + 2 {
		image("body.pdf", page: n - 2, width: 100%, height: 100%)
	}
]

// Work inward from the outer sheet. Swap left and right on each reverse.
#for side in range(int(total / 2)) {
	let low = side + 1
	let high = total - side
	if calc.even(side) { panel(high) + panel(low) } else { panel(low) + panel(high) }
	pagebreak(weak: true)
}
