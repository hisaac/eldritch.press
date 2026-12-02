"""Executable examples for the editorial HTML-to-Markdown converter."""

import pytest


def convert(source: str) -> str:
	# Import at test time so the examples collect before the module exists.
	from miskatron.html_import import html_to_markdown

	return html_to_markdown(source)


@pytest.mark.parametrize(
	("source", "markdown"),
	[
		("A <i>quiet</i> room.", "A *quiet* room."),
		("<em>Listen</em>!", "*Listen*!"),
		("How <b>very</b> odd.", "How **very** odd."),
		("<strong>Stop</strong>.", "**Stop**."),
	],
	ids=["i", "em", "b", "strong"],
)
def test_inline_emphasis(source: str, markdown: str) -> None:
	assert convert(source) == markdown


def test_join_source_wraps_without_losing_word_boundaries() -> None:
	assert convert("A bell\nrang <i>very\nsoftly</i>, then stopped.") == (
		"A bell rang *very softly*, then stopped."
	)


@pytest.mark.parametrize(
	"source",
	[
		"&ldquo;It&rsquo;s &lsquo;late&rsquo;.&rdquo;",
		"&#8220;It&#8217;s &#8216;late&#8217;.&#8221;",
		"“It’s ‘late’.”",
	],
	ids=["named", "numeric", "literal"],
)
def test_straighten_quotes(source: str) -> None:
	assert convert(source) == "\"It's 'late'.\""


def test_decode_other_entities_exactly_once() -> None:
	assert convert("A &amp; B &mdash; written &amp;rsquo;.") == "A & B — written &rsquo;."


@pytest.mark.parametrize("br", ["<br>", "<br />"])
def test_lone_break_stays_visible(br: str) -> None:
	assert convert(f"Here lies Ada.{br}May she rest.") == "Here lies Ada.\\\nMay she rest."


SPACER = "<img src='/pics/PixelClear.gif' width='25' height='1' alt='     '>"


def test_spacer_paragraph_pattern_becomes_one_blank_line() -> None:
	assert convert(f"One.<br />\n\n\n{SPACER}Two.") == "One.\n\nTwo."


def test_final_break_does_not_leave_a_hard_break_or_empty_paragraph() -> None:
	assert convert("The end.<br />\n") == "The end."


def test_blockquote_preserves_paragraphs_and_ends_before_following_prose() -> None:
	source = f"<blockquote>One.<br />\n\n{SPACER}<i>Two.</i></blockquote>Three."
	assert convert(source) == "> One.\n>\n> *Two.*\n\nThree."


@pytest.mark.parametrize(
	"protected",
	[
		"<A  href='page?a=1&amp;b=2'>\n<i>It&rsquo;s  here.</i></A>",
		"<img src='map.gif' alt='The “old” map'>",
		"<!-- <i>don&rsquo;t</i>\n  edit -->",
		"<div><div>One.</div>\n  <b>Two.</b></div>",
	],
	ids=["link", "ordinary-image", "comment", "nested-wrapper"],
)
def test_preserve_unknown_html_verbatim_and_resume_conversion(protected: str) -> None:
	assert convert(f"{protected} <em>Next</em>.") == f"{protected} *Next*."
