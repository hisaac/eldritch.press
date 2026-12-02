# HTML Import Implementation Plan

> Pairing agreement: the assistant writes and runs the tests. The user writes all implementation code, including CLI registration. No commits unless requested.

**Goal:** Turn a UTF-8 HTML story fragment into a reviewable Markdown draft.

**Architecture:** Test a pure `html_to_markdown(source: str) -> str` function in `cli/miskatron/html_import.py` first. Add the `msk import-html PATH` adapter in `cli/miskatron/commands/import_html.py` and register it in `cli/miskatron/cli.py` last.

**Tech stack:** Python `html.parser.HTMLParser`, argparse, pytest. No new dependencies.

**Spec:** `docs/specs/2026-11-28-html-import-design.md`

## Global constraints

Only convert recognized markup. Preserve original unsupported regions, not reconstructed HTML. Write only to stdout. Use fictional inputs for automated tests; reserve the real story for manual review.

## Review focus

Guard against losing spaces next to italics, decoding an escaped entity twice, emitting a dangling final break, swallowing prose after a void element, and overwriting a previously reviewed Markdown file.

## TDD rounds

Use `cli/tests/test_html_import.py` for converter tests. Each checkbox may take several red–green cycles: introduce one example, run the focused test and confirm the expected failure, hand off for implementation, then rerun before adding another example. Refactor only on green.

- [ ] **Inline emphasis.** Start with `assert html_to_markdown('A <i>quiet</i> room.') == 'A *quiet* room.'`. Then cover `em`, `b`, `strong`, and punctuation immediately after a closing tag.
- [ ] **Prose wraps.** `A <i>quiet\nroom</i>, indeed.` becomes `A *quiet room*, indeed.` Check wrapping outside tags too.
- [ ] **Entities.** Check named, numeric, and literal curly single and double quotes; `&amp;rsquo;` becomes `&rsquo;`, not an apostrophe. Include a non-quote reference such as `&mdash;` → `—`.
- [ ] **Breaks.** Between words, both `br` spellings emit a backslash followed by a newline. Test the blank-line-plus-`/pics/PixelClear.gif` pattern separately: expect one blank line and no image. A final break after prose produces no dangling marker.
- [ ] **Blockquotes.** Assert `> ` before quoted text and `>` on the blank line separating quoted paragraphs. Include prose after the quote to check where quoting stops.
- [ ] **Protected HTML.** Use an unsupported link containing emphasis, whitespace and entities; assert exact preservation. Then cover a non-spacer image followed by convertible prose, a comment, and an unsupported wrapper.
- [ ] **CLI boundary.** In `cli/tests/test_import_html_command.py`, invoke the new subcommand against a temporary UTF-8 input and capture stdout. Check rendered Markdown, unchanged input, no newly created sibling, and an existing `.md` left intact.

After each change run the focused pytest case, then the converter tests to catch regressions. At the end run `mise run check` and inspect stdout from `msk import-html` on *The Beast in the Cave* for paragraph spacing, inline emphasis, and `rushlight's`.
