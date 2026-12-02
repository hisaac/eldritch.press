"""Exercise the import command without touching real story files."""

import sys
from pathlib import Path

import pytest

from miskatron.cli import main


@pytest.mark.parametrize("has_draft", [False, True], ids=["no-draft", "reviewed-draft"])
def test_import_html_writes_only_to_stdout(
	tmp_path: Path,
	monkeypatch: pytest.MonkeyPatch,
	capsys: pytest.CaptureFixture[str],
	has_draft: bool,
) -> None:
	source = tmp_path / "bell.html"
	original = "<i>Café</i> &amp; bell.\n".encode("utf-8")
	source.write_bytes(original)
	draft = source.with_suffix(".md")
	if has_draft:
		draft.write_bytes(b"Reviewed text.\n")
	before = set(tmp_path.iterdir())
	monkeypatch.chdir(tmp_path)
	monkeypatch.setattr(sys, "argv", ["msk", "import-html", str(source)])

	main()

	assert capsys.readouterr().out == "*Café* & bell.\n"
	assert set(tmp_path.iterdir()) == before
	assert source.read_bytes() == original
	if has_draft:
		assert draft.read_bytes() == b"Reviewed text.\n"
