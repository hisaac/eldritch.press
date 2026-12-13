# eldritch.press

A little repo where I'm converting H.P. Lovecraft stories in the public domain to Markdown syntax.

Miskatron generates browser HTML, EPUBs, and printable A4 and A5 PDFs from those sources. Start with the [agent handoff](docs/handoff.md) for current
status and next steps, or the [publishing design](docs/specs/2026-11-18-epub-publishing-design.md)
for the agreed direction.

## Repository layout

- `stories/source/` holds the Markdown, metadata, and cover art for each story.
- `stories/generated/` holds the tracked catalog, browser pages, unpacked EPUBs, and print sources.
- `cli/` holds the Python project, including its conversion templates, styles, and tests.
- `docs/` holds project notes and publishing specs.
- `stories/.dist/` holds the assembled site and downloads for GitHub Pages.

Run the commands below from the repository root.

## Python development

Run `mise install` to install Pandoc, Typst, and the project tools, then `mise deps install` to sync the Python environment.

- `mise run check` runs Ruff lint, formatting checks, ty type checking, and tests.
- `mise run test` runs the pytest suite.
- `mise run format` formats Python files using tabs and LF line endings.
- `mise run lint` runs Ruff lint and formatting checks only.
- `mise run typecheck` runs ty only.

Ruff uses its default lint rules plus import sorting. Tool versions are locked in
`cli/uv.lock`.

## Libraries

A library contains a `source/` directory, a tracked `generated/` preview, and an ignored `.dist/` site with downloads. Both commands default to the public `stories/` library. Pass any library root, including an absolute path, to select another one.

```sh
mise exec -- msk generate stories/
mise exec -- msk dist stories/
```

The parent repository ignores `private/`. On a new checkout, clone your private repository there or initialize a new one with `git init private`, create `private/source/`, and add `/.dist/` to `private/.gitignore`. Put each book in `private/source/<author>/<story>/` with `book.yaml` and `<story>.md`. Track sources and generated previews in that repository. Use `git -C private status` to inspect its changes.

```sh
mise run generate-private
mise run dist-private
mise exec -- msk generate private/source/author/story/ --format epub
```

Open `private/generated/index.html` for the preview or `private/.dist/index.html` for the complete local site. Only `stories/.dist/` is deployed by GitHub Pages. Keep private books outside `stories/source/`, which is searched recursively for every `book.yaml`.

## Building the website

Run `mise run generate` to refresh the tracked previews without changing downloads. You can also pass a source, author, or story directory to `msk generate`. A partial preview replaces the library’s entire `generated/` directory with the selection. Run a full generation before committing previews.

Run `mise run dist` to refresh both `generated/` and `.dist/` for the whole library in one pass. Miskatron copies the generated pages and assets, adjusts download links, packages the unpacked EPUBs, and compiles both PDF sizes from the generated Typst files. Both trees are staged inside the library before installation. If packaging fails, the previous previews and downloads stay in place.

The older `msk build`, `mise run build`, and `mise run build-private` commands remain available as aliases.

Each story has three directories under `<author>/<title>/`. In `stories/generated/`,
`web/` contains the browser page and assets, `ebook/` contains the unpacked EPUB,
and `print/story.typ` is the Typst source for both PDF sizes.
For example, from a story's `stories/generated/.../print/` directory, run
`typst compile --input paper=a5 story.typ sample.pdf` to render the A5 edition.
In `stories/.dist/`, the web page links to the packaged EPUB in `ebook/` and PDFs in `print/`.

Run `mise run generate` to preview the complete site at `stories/generated/index.html` and inspect the unpacked EPUBs.
Run `mise run dist` to assemble the distributable site and downloads in `stories/.dist/`. Open
`stories/.dist/index.html` to browse the catalog and download an HTML file, EPUB, or PDF from a story page. GitHub Pages builds and deploys this directory on
pushes to `main`. Reviewable editions are tracked in Git. Distribution files are Git-ignored.

## Downloading a standalone HTML edition

Each story page links to `web/download/<story>.html` within its edition directory. The file contains the title, byline, story text, and a small inline stylesheet. It omits site navigation and cover art. `mise run generate` creates the file alongside the preview, and `mise run dist` copies it unchanged into the published site.

## Building an EPUB

From the repository root, run:

```sh
mise exec -- msk generate --format epub stories/source/lovecraft-h-p/the-tomb/
```

The book is written to `stories/.dist/lovecraft-h-p/the-tomb/ebook/the-tomb.epub`. Review its exact
unpacked contents under `stories/generated/lovecraft-h-p/the-tomb/ebook/`. Rebuilding
replaces that directory. Make corrections in the sources or generator.

The title page and publication note precede the story. Add an optional
`editorial.md` beside `book.yaml` to extend the note, and `cover.png` for a
library cover. Pandoc generates the EPUB contents with a minimal `cli/styles/ebook.css` so readers control the typography. Its identifier comes
from the author and story directory names. The initial edition uses a fixed
modification date in `cli/miskatron/formats/epub.py` for reproducible builds.

## Building PDFs

Pandoc reads the story Markdown and writes the browser HTML fragment. Miskatron
shares the typographically formatted fragment with the EPUB and Typst writers.
Jinja supplies the browser page and catalog layout. Browser printing uses
`cli/styles/story.css`; downloadable PDFs use `cli/templates/story.typst`,
with 17 mm margins and numbered pages in reading order.

To generate only the A5 PDF under `stories/.dist/<author>/<title>/print/`, run:

```sh
mise exec -- msk generate --format pdf --paper A5 stories/source/lovecraft-h-p/the-tomb/
```

Omit `--paper` to generate both sizes.
