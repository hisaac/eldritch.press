"""Locate a library and keep its sources, previews, and downloads together."""

from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class Library:
	"""The directories belonging to one independent set of stories."""

	root: Path

	@property
	def source(self) -> Path:
		return self.root / "source"

	@property
	def generated(self) -> Path:
		return self.root / "generated"

	@property
	def dist(self) -> Path:
		return self.root / ".dist"

	@classmethod
	def from_path(cls, directory: Path) -> Library:
		"""Accept a library root or a directory inside its source tree."""
		if not directory.is_dir():
			raise ValueError(f"Not a directory: {directory}")

		path = directory.absolute()
		if (path / "source").is_dir():
			library = cls(path.resolve())
		else:
			for parent in (path, *path.parents):
				if parent.name == "source":
					library = cls(parent.parent.resolve())
					break
			else:
				raise ValueError(
					f"Expected a library or a directory under source/: {directory}"
				)

		for tree in (library.source, library.generated, library.dist):
			if tree.is_symlink():
				raise ValueError(f"Library directories cannot be symlinks: {tree}")

		selected = directory.resolve()
		if selected != library.root and not selected.is_relative_to(library.source):
			raise ValueError(f"Directory outside library source: {directory}")
		return library
