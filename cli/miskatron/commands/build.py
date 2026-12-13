"""Handle msk build for a selected story, author, or source directory."""

import argparse
from pathlib import Path

from miskatron import publish
from miskatron import story as stories
from miskatron.formats import epub, pdf
from miskatron.library import Library


def configure(parser: argparse.ArgumentParser) -> None:
	"""Register the source directory, output format, and optional PDF paper size."""
	parser.add_argument(
		"directory",
		type=Path,
		nargs="?",
		default=Path("stories"),
		help="library root or directory under source/ (default: stories)",
	)
	parser.add_argument("--format", choices=("html", "epub", "pdf"), default="html")

	parser.add_argument(
		"--paper",
		type=str.upper,
		choices=pdf.PAPER_SIZES,
		help="Paper size for --format pdf (default: both)",
	)
	parser.set_defaults(run=run)


def run(args: argparse.Namespace) -> None:
	"""Build a preview catalog or generate the requested downloads for each story found."""
	if args.paper and args.format != "pdf":
		raise ValueError("--paper requires --format pdf")

	library = Library.from_path(args.directory)
	directory = args.directory.resolve()
	folders = stories.discover_stories(
		library.source if directory == library.root else directory
	)
	if args.format == "html":
		publish.build_site(folders, library, sources_only=True)
		return

	for folder in folders:
		story = stories.load_story(folder)
		if args.format == "epub":
			archive = epub.build_epub(
				story, folder, library.dist, unpack_root=library.generated
			)
			print(f"Wrote {archive}")
		elif args.format == "pdf":
			pdf.write_pdfs(
				story,
				library.dist / folder.parent.name / folder.name / "print",
				folder.name,
				(args.paper,) if args.paper else pdf.PAPER_SIZES,
			)
