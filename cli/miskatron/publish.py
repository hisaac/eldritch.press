"""Generate reviewable editions and package them for distribution."""

import shutil
from contextlib import ExitStack
from pathlib import Path
from tempfile import TemporaryDirectory

from miskatron import render
from miskatron import story as stories
from miskatron.formats import epub, pdf, web
from miskatron.library import Library


def _replace_outputs(outputs: dict[Path, Path]) -> None:
	"""Install staged files or directories, restoring earlier outputs if a move fails."""
	with ExitStack() as rollback:
		for staged, target in outputs.items():
			target.parent.mkdir(parents=True, exist_ok=True)
			if target.exists():
				previous = staged.with_name(staged.name + ".previous")
				target.rename(previous)
				rollback.callback(previous.rename, target)
			staged.rename(target)
			rollback.callback(target.rename, staged)
		rollback.pop_all()


def generate(
	library: Library, folders: list[Path], *, distribute: bool = False
) -> None:
	"""Stage a preview and optionally package it before replacing either tree."""
	# Keep renames on the library's filesystem, including for external libraries.
	with TemporaryDirectory(dir=library.root) as tmp:
		generated = Path(tmp) / "generated"
		outputs = {generated: library.generated}
		keys = generate_site(library, folders, generated)

		if distribute:
			site = Path(tmp) / "dist"
			package_site(library, generated, site, keys)
			outputs[site] = library.dist
		_replace_outputs(outputs)
		for target in outputs.values():
			print(f"Wrote {target / 'index.html'}")


def generate_site(library: Library, folders: list[Path], generated: Path) -> list[Path]:
	"""Render each story once and return its author/story path for packaging."""
	stylesheet = web.write_stylesheet(generated)
	entries = []
	keys = []
	for folder in folders:
		story = stories.load_story(folder)
		print(f"Generating {story.title} by {story.author}")
		content = render.generate_html(story)
		key = Path(folder.parent.name) / folder.name
		keys.append(key)
		root = generated / key
		epub.write_contents(story, content, folder, root / "ebook")
		pdf.write_print_source(story, content, root / "print")
		page = web.write_story_page(
			story,
			folder,
			root / "web",
			content=content,
			download_root=_download_root(library, key),
			stylesheet_href=stylesheet.relative_to(
				root / "web", walk_up=True
			).as_posix(),
		)
		entries.append((story, page.relative_to(generated).as_posix()))
	web.write_catalog(generated, entries)
	return keys


def _download_root(library: Library, key: Path) -> Path:
	"""Compute links from the final preview location, independent of staging."""
	return (library.dist / key).relative_to(
		library.generated / key / "web", walk_up=True
	)


def package_site(
	library: Library, generated: Path, site: Path, keys: list[Path]
) -> None:
	"""Copy browser assets, package unpacked books, and compile the print sources."""
	site.mkdir()
	for name in ("index.html", "story.css"):
		shutil.copyfile(generated / name, site / name)
	for key in keys:
		root = generated / key
		target = site / key
		web.copy_for_distribution(
			root / "web", target / "web", _download_root(library, key)
		)
		epub.package(root / "ebook", target / "ebook" / f"{key.name}.epub")
		pdf.write_pdfs(
			root / "print/story.typ", target / "print", key.name, pdf.PAPER_SIZES
		)


def generate_download(
	library: Library, folder: Path, edition: str, paper: str | None
) -> None:
	"""Generate a selected download without replacing the rest of the catalog."""
	story = stories.load_story(folder)
	content = render.generate_html(story)
	key = Path(folder.parent.name) / folder.name
	target = library.dist / key
	with TemporaryDirectory(dir=library.root) as tmp:
		if edition == "epub":
			tree = Path(tmp) / "ebook"
			archive = Path(tmp) / f"{folder.name}.epub"
			epub.write_contents(story, content, folder, tree)
			epub.package(tree, archive)
			download = target / "ebook" / archive.name
			_replace_outputs(
				{tree: library.generated / key / "ebook", archive: download}
			)
			print(f"Wrote {download}")
		else:
			source = pdf.write_print_source(story, content, Path(tmp))
			pdf.write_pdfs(
				source,
				target / "print",
				folder.name,
				(paper,) if paper else pdf.PAPER_SIZES,
			)
