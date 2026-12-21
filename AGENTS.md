# Repository Guidelines

## Collaboration Style

The user is learning Python and wants to write implementation code personally. Default to explanations, small examples, reviews, and suggested next steps. Edit implementation only when explicitly asked; requests for tests, tooling, or documentation authorize those changes. Explain Python idioms plainly. Prefer long-form command flags where available.

Read [the handoff](docs/handoff.md) for current status and [the publishing design](docs/specs/2026-11-18-epub-publishing-design.md) for decisions. Keep specs in `docs/specs/`.

## Project Structure

Mise and Zsh publish individual public-domain stories. The publisher generates Markdown downloads and uses Pandoc for HTML, EPUB, and A4, A5, and US Letter PDFs with the Typst PDF engine. Collections are out of scope.

- `stories/source/<author>/<story>/<story>.md`: authoritative story text.
- `book.yaml` beside each story: title, author, integer publication year, and optional language (defaults to `en`).
- `scripts/publish.zsh` coordinates publishing. Pandoc Lua scripts in `scripts/lua/` handle book metadata, the catalog, and EPUB navigation. Templates and styles are in `templates/` and `styles/`.
- `scripts/test-integration.zsh` tests publishing with temporary fictional libraries.
- `stories/generated/`: tracked web pages, standalone HTML, and unpacked EPUBs for review.
- `stories/.dist/`: assembled website and downloadable HTML, EPUBs, and PDFs, deployed by GitHub Pages.
- `reference/`: archived sources; preserve unless explicitly working on them.

## Development Commands

Run commands from the repository root with Mise installed.

- `mise bootstrap`: install Zsh and the publishing tools.
- `mise run test` runs both suites.
- `mise run test-unit` runs `scripts/test-unit.zsh`.
- `mise run test-integration` runs publishing tests.
- `mise run check` (aliases `chk` and `lint`) runs linters with hk.
- `mise run fix` (alias `format`) runs formatters with hk.
- `mise run generate`: refresh the tracked public previews. A directory argument restricts and replaces the preview catalog.
- `mise run dist`: generate and package the entire public library.

`clean` deletes generated/build output. `nuke` also deletes Git-ignored files, including `.env`; do not run either as routine verification.

## Style and Verification

Follow `.editorconfig`: UTF-8, LF, tabs, final newline, no trailing whitespace. Use lowercase hyphenated story paths. Preserve wording, punctuation, and semantic Markdown structure.

Keep story loading independent of output formats. Generated publications must be reproducible from sources; fix generators rather than hand-editing output. Test meaningful behavior with fake data, including text and inline-whitespace preservation. Run relevant checks before claiming completion.

## Commits and Reviews

Use short, descriptive commit subjects matching history. Keep changes focused. Describe behavior, verification, and any regenerated output changes. Do not commit or push unless requested.
