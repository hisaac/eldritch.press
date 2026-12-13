"""Build a complete library's site and downloads."""

import argparse
from pathlib import Path

from miskatron import publish, story
from miskatron.library import Library


def configure(parser: argparse.ArgumentParser) -> None:
	parser.add_argument(
		"directory",
		type=Path,
		nargs="?",
		default=Path("stories"),
		help="library root (default: stories)",
	)
	parser.set_defaults(run=run)


def run(args: argparse.Namespace) -> None:
	library = Library.from_path(args.directory)
	if args.directory.resolve() != library.root:
		raise ValueError("dist requires a library root")
	publish.generate(library, story.discover_stories(library.source), distribute=True)
