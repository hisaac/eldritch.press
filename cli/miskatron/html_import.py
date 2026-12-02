from html.parser import HTMLParser


class _MarkdownParser(HTMLParser):
	def __init__(self) -> None:
		super().__init__(convert_charrefs=False)
		self.parts: list[str] = []

	def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
		if tag == "i":
			self.parts.append("*")

	def handle_endtag(self, tag:str) -> None:
		if tag == "i":
			self.parts.append("*")

	def handle_data(self, data: str) -> None:
		self.parts.append(data)


def html_to_markdown(source: str) -> str:
	parser = _MarkdownParser()
	parser.feed(source)
	parser.close()
	return "".join(parser.parts)
