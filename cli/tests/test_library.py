"""Keep catalogs, review files, and downloads within the chosen library."""

from pathlib import Path

import pytest

from miskatron import cli
from miskatron.library import Library


def make_story(root, title):
	folder = root / "source/writer/evening"
	folder.mkdir(parents=True)
	(folder / "book.yaml").write_text(
		f"title: {title}\nauthor: Writer\npublished: 1900\n"
	)
	(folder / "evening.md").write_text(f"Text of {title}.")
	return folder


def contents(root):
	return {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()}


def test_independent_libraries(tmp_path, monkeypatch):
	monkeypatch.chdir(tmp_path)
	public = Path("stories")
	private = Path("private")
	make_story(public, "Sunrise")
	book = make_story(private, "Moonlight")

	def run(*args):
		monkeypatch.setattr("sys.argv", ["msk", *args])
		cli.main()

	run("generate")
	run("dist")
	before = contents(public)
	run("generate", str(book), "--format", "epub")
	assert (private / ".dist/writer/evening/ebook/evening.epub").is_file()
	assert (private / "generated/writer/evening/ebook/mimetype").is_file()
	run("generate", str(book.parent), "--format", "pdf", "--paper", "A5")
	assert (private / ".dist/writer/evening/print/evening-a5.pdf").is_file()
	assert contents(public) == before

	run("generate", "private")
	run("dist", "private")
	assert contents(public) == before
	before = contents(private)
	run("build", "stories/source")
	run("dist", "stories")
	assert contents(private) == before
	assert not Path(".dist").exists()
	for root, title, excluded in [
		(public, "Sunrise", "Moonlight"),
		(private, "Moonlight", "Sunrise"),
	]:
		for tree in ("generated", ".dist"):
			catalog = (root / tree / "index.html").read_text()
			assert title in catalog and excluded not in catalog
		page = root / "generated/writer/evening/web/index.html"
		link = "../../../../.dist/writer/evening/ebook/evening.epub"
		assert f'href="{link}"' in page.read_text()
		assert (page.parent / link).samefile(
			root / ".dist/writer/evening/ebook/evening.epub"
		)


def test_external_library(tmp_path, monkeypatch):
	work = tmp_path / "work"
	work.mkdir()
	monkeypatch.chdir(work)
	root = tmp_path / "other books"
	book = make_story(root, "Evening")
	for directory in (root, root / "source", book.parent, book):
		assert Library.from_path(directory).root == root.resolve()
	monkeypatch.setattr("sys.argv", ["msk", "generate", str(book)])
	cli.main()
	assert (root / "generated/index.html").is_file()
	assert not list(work.iterdir())


def test_invalid_selection_preserves_outputs(tmp_path, monkeypatch):
	monkeypatch.chdir(tmp_path)
	book = make_story(Path("stories"), "Evening")
	make_story(Path("private"), "Midnight")
	Path("stories/generated").mkdir()
	Path("stories/generated/index.html").write_text("Existing catalog")
	Path("private/generated").symlink_to(
		Path("stories/generated").resolve(), target_is_directory=True
	)
	before = contents(tmp_path)
	for command, directory in [
		("generate", "."),
		("generate", "stories/generated"),
		("generate", "stories/source/missing"),
		("generate", "private"),
		("dist", str(book)),
	]:
		monkeypatch.setattr("sys.argv", ["msk", command, directory])
		with pytest.raises(SystemExit) as error:
			cli.main()
		assert error.value.code == 2
		assert contents(tmp_path) == before


def test_dist_generates_and_packages_the_same_editions(tmp_path, monkeypatch):
	from zipfile import ZIP_STORED, ZipFile

	from miskatron import render

	monkeypatch.chdir(tmp_path)
	root = Path("stories")
	folder = make_story(root, "Evening")
	preview = root / "generated/writer/evening"
	downloads = root / ".dist/writer/evening"
	monkeypatch.setattr("sys.argv", ["msk", "dist"])
	calls = []
	original = render.generate_html

	def record(story):
		calls.append(story.title)
		return original(story)

	monkeypatch.setattr(render, "generate_html", record)
	cli.main()
	assert calls == ["Evening"]
	assert (preview / "print/story.typ").is_file()
	assert not list(preview.rglob("*.pdf"))
	assert not list(downloads.rglob("*.typ"))
	assert (downloads / "web/index.html").read_text() == (
		(preview / "web/index.html")
		.read_text()
		.replace("../../../../.dist/writer/evening/", "../")
	)
	archive = downloads / "ebook/evening.epub"
	with ZipFile(archive) as book:
		first = book.infolist()[0]
		assert first.filename == "mimetype" and first.compress_type == ZIP_STORED
		assert {Path(name): book.read(name) for name in book.namelist()} == contents(
			preview / "ebook"
		)

	(folder / "evening.md").write_text("Revised story.")
	cli.main()
	assert calls == ["Evening", "Evening"]
	for tree in (preview, downloads):
		assert "Revised story." in (tree / "web/index.html").read_text()
	assert "Revised story." in (preview / "print/story.typ").read_text()
	with ZipFile(archive) as book:
		assert b"Revised story." in book.read("EPUB/text/ch002.xhtml")


@pytest.mark.parametrize("failure", ["compile", "install"])
def test_dist_failure_preserves_both_trees(tmp_path, monkeypatch, failure):
	monkeypatch.chdir(tmp_path)
	root = tmp_path.resolve() / "stories"
	make_story(root, "Evening")
	for name in ("generated", ".dist"):
		(root / name).mkdir()
		(root / name / "index.html").write_text(f"Old {name}")
	before = contents(root)
	original = Path.rename

	def fail_install(path, target):
		if target == root / ".dist" and path.name == "dist":
			raise OSError("Cannot install site")
		return original(path, target)

	def fail_compile(*args):
		raise RuntimeError("Cannot compile PDF")

	if failure == "install":
		monkeypatch.setattr(Path, "rename", fail_install)
	else:
		monkeypatch.setattr("miskatron.formats.pdf.write_pdfs", fail_compile)
	monkeypatch.setattr("sys.argv", ["msk", "dist"])
	with pytest.raises(SystemExit) as error:
		cli.main()
	assert error.value.code == 2
	assert contents(root) == before
