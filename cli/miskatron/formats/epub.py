"""Finalize Pandoc’s EPUB with a story landmark and reproducible edition timestamps."""

import re
from datetime import UTC, datetime
from pathlib import Path
from tempfile import TemporaryDirectory
from xml.dom import minidom
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo

from miskatron import render
from miskatron.story import Story

EDITION_DATE = datetime(2026, 11, 19, tzinfo=UTC)


def add_story_landmark(nav: bytes) -> bytes:
	"""Link the EPUB landmarks menu to the same story opening as its TOC."""
	document = minidom.parseString(nav)
	links = document.getElementsByTagName("a")
	story_link = next(a for a in links if a.getAttribute("href").endswith("#story"))
	landmarks = next(
		n
		for n in document.getElementsByTagName("nav")
		if n.getAttribute("epub:type") == "landmarks"
	)

	item = document.createElement("li")
	link = document.createElement("a")
	link.setAttribute("href", story_link.getAttribute("href"))
	link.appendChild(document.createTextNode("Start of story"))
	link.setAttribute("epub:type", "bodymatter")
	item.appendChild(link)
	landmarks.getElementsByTagName("ol")[0].appendChild(item)
	return document.toxml(encoding="utf-8")


def write_contents(story: Story, content: str, folder: Path, output: Path) -> None:
	"""Extract Pandoc's EPUB into a fresh staging tree and finalize it for review."""
	key = Path(folder.parent.name) / folder.name
	with TemporaryDirectory() as tmp:
		raw = Path(tmp) / "pandoc.epub"
		render.generate_epub(
			story,
			content,
			raw,
			source_dir=folder,
			identifier=f"https://eldritch.press/{key.as_posix()}/",
		)
		with ZipFile(raw) as source:
			source.extractall(output)

	nav = output / "EPUB/nav.xhtml"
	nav.write_bytes(add_story_landmark(nav.read_bytes()))
	manifest = output / "EPUB/content.opf"
	data, count = re.subn(
		rb'(<dc:date id="epub-date">|<meta property="dcterms:modified">)[^<]+',
		lambda match: match[1] + EDITION_DATE.strftime("%Y-%m-%dT%H:%M:%SZ").encode(),
		manifest.read_bytes(),
	)
	if count != 2:
		raise ValueError("Expected both Pandoc edition timestamps in the EPUB manifest")
	manifest.write_bytes(data)


def package(tree: Path, archive: Path) -> None:
	"""Package the reviewed files with a stable order and fixed ZIP timestamps."""
	archive.parent.mkdir(parents=True, exist_ok=True)
	mimetype = tree / "mimetype"
	files = sorted(p for p in tree.rglob("*") if p.is_file() and p != mimetype)
	with ZipFile(archive, "w") as book:
		# EPUB requires mimetype first and uncompressed.
		for path in [mimetype, *files]:
			entry = ZipInfo(
				path.relative_to(tree).as_posix(), EDITION_DATE.timetuple()[:6]
			)
			entry.compress_type = ZIP_STORED if path == mimetype else ZIP_DEFLATED
			book.writestr(entry, path.read_bytes())
