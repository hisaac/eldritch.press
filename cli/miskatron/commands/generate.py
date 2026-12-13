"""Handle msk generate for a selected story, author, or source directory."""

import argparse
from pathlib import Path

from miskatron import publish
from miskatron import story as stories
from miskatron.formats import pdf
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
		publish.generate(library, folders)
		return

	for folder in folders:
		publish.generate_download(library, folder, args.format, args.paper)
