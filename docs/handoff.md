# Miskatron Handoff

## Current publishing layout

Use `mise bootstrap`, then `mise run check`, `mise run test`, and `mise run dist`. The active publisher is `scripts/publish.zsh` with Pandoc templates in `templates/`, CSS in `styles/`, and Lua helpers in `scripts/lua/`. Pandoc reads the Markdown directly for each format. PDFs use `--pdf-engine=typst` without a tracked Typst intermediate. `mise run generate` refreshes tracked HTML and unpacked EPUBs. `mise run dist` also produces the complete downloadable site under `stories/.dist/`. The private tasks operate on the separate ignored `private/` library. Import with `mise run import-html PATH`. See the [README](../README.md) for the current commands.

## Working With the User

The user wants to learn Python by writing the implementation personally. Act as a guide: explain idioms, offer focused examples, inspect their work, and suggest the next small step. They have explicitly delegated tests, tooling, and documentation on occasion; that does not authorize taking over all implementation. Use long-form CLI flags when available. No automatic commits or pushes.

## Decisions to Preserve

- One story per publication; no collections.
- Shared Markdown text and sidecar `book.yaml` for HTML, EPUB, and typeset PDFs. Language defaults to `en` only when absent.
- Fully generated outputs, with inspectable generated contents tracked for diffs. Never fix publications by hand-editing output.
- Standards-first EPUBs, minimal EPUB styling, editorial front matter before the story, and a standard `bodymatter` landmark. Reader-specific additions require a demonstrated need.
- Keep HTML downloads self-contained. Publish Markdown downloads as CommonMark with a title, byline, and home page link. Reading PDFs come in A4, A5, US Letter, and US Statement. `templates/booklet.typ` pairs folded pages for short-edge duplex printing on landscape A4 and US Letter.
- Mise supplies the tools. Zsh orchestrates the build and Pandoc Lua handles format-specific logic. Documentation lives in `docs/`, specs in `docs/specs/`.
