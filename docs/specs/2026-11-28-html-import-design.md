# First-pass HTML import

Status: Superseded. The implemented `mise run import-html PATH` delegates conversion to Pandoc with `--from=html --to=markdown --wrap=none`. The custom parser and source-specific rules below were part of the original proposal. See the [README](../../README.md#importing-and-editing-stories) for current usage.

## Command

Proposed interface: `mise run import-html PATH` reads a UTF-8 HTML fragment and writes Markdown to stdout. It does not modify the input, create a sibling file, or publish anything. Keep the string-to-string conversion separate from CLI file handling.

## Conversion rules

- Join ordinary prose wraps with a space, including inside emphasis. Preserve word boundaries and punctuation adjacency across inline tags: `a <i>word</i>, then` becomes `a *word*, then`.
- Convert `i` and `em` to `*italics*`, `b` and `strong` to `**bold**`, and `blockquote` to `>`-prefixed Markdown. Keep distinct quoted paragraphs, including a quoted blank line between them.
- A lone `br` (including `br />`) becomes a visible Markdown hard break: a backslash followed by a newline. In the Beast fragment, `br` followed by a blank source line and the `/pics/PixelClear.gif` indentation image instead starts a new paragraph. Emit one blank line, with no indentation image. Do not infer that other images are decorative. Do not add an empty paragraph or a dangling hard break at end of input.
- Decode HTML character references once in converted text. Map curly single and double quotation marks to their straight counterparts whether literal, named, or numeric. Leave other punctuation alone.
- Copy unsupported markup from the input without decoding entities, straightening quotes, normalizing whitespace, or converting nested tags inside it. An unknown paired element is protected through its matching end tag; a void element such as `img` protects only itself. Preserve comments as well. This version targets story fragments, not extraction from a full webpage: an unsupported wrapper protects its contents too.

## Approaches

Use Python’s standard-library `html.parser.HTMLParser` to recognize markup, with automatic character-reference conversion disabled. Use original source slices for protected regions rather than reconstructing HTML from parsed attributes. Pandoc is already available, but would convert elements outside the supported set unless they were protected separately. No new dependency is needed.

## Acceptance checks

Use fictional fragments for automated tests: prose wrapped inside emphasis, punctuation touching a closing tag, both spellings of a line break, the paragraph spacer pattern, multi-paragraph blockquotes, and literal, named, numeric, and once-escaped entities. Check that an unsupported link containing emphasis and entities survives verbatim, and that conversion resumes immediately after an ordinary image. Exercise the CLI with a temporary input and captured stdout. Use *The Beast in the Cave* for manual comparison without changing the original or overwriting reviewed Markdown.
