"""Check the editorial HTML-to-Markdown converter."""

from miskatron.html_import import html_to_markdown


def test_inline_emphasis() -> None:
	assert html_to_markdown("A <i>quiet</i> room.") == "A *quiet* room."
