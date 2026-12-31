#let sheet = sys.inputs.sheet
#let book = json(bytes(sys.inputs.book))
#let pages = int(sys.inputs.pages)
#set document(title: book.title, author: book.author, date: none)
#set page(paper: sheet, flipped: true, margin: 0pt)

// Reserve the cover, its reverse, and at least one blank back page.
#let total = 4 * calc.ceil((pages + 3) / 4)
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
