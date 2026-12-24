# eldritch.press

A little repo where I'm converting H.P. Lovecraft stories in the public domain to Markdown syntax.

Mise runs the Zsh publishing scripts. Pandoc reads each story as Markdown and writes the web page, standalone HTML download, EPUB, and four PDF sizes. Typst is Pandoc’s PDF engine. Each publication contains one story.

## Getting started

Run these commands from the repository root with Mise installed. The tests also use `unzip`. Bootstrap installs Zsh through Homebrew on macOS or APT on Ubuntu if the package is missing.

```sh
mise bootstrap
mise run check
mise run test
mise run dist
```

Mise supplies Pandoc, Typst, yq, Node, and Prettier. Open `stories/.dist/index.html` to browse the local site. GitHub Pages deploys only this directory on pushes to `main`.

## Commands

| Command | Result |
| --- | --- |
| `mise run generate` | Refresh the catalog, web pages, HTML and Markdown downloads, unpacked EPUBs, and PDFs in `stories/generated/`. |
| `mise run dist` | Refresh those same files and build the complete site, packaged EPUBs, and A4, A5, US Letter, and US Statement PDFs in `stories/.dist/`. |
| `mise run open` | Open the existing `stories/.dist/index.html` in the default browser without rebuilding. |
| `mise run import-html story.html` | Print a Pandoc Markdown draft to stdout. |
| `mise run test` | Run both test suites. |
| `mise run test-unit` | Run unit tests. |
| `mise run test-integration` | Publish fictional stories in temporary libraries and check the results. |
| `mise run check` | Run linters with hk (aliases `chk` and `lint`). |
| `mise run fix` | Run formatters with hk (alias `format`). |

For text files, `check` flags unresolved merge conflicts and formatting issues. `fix` removes UTF-8 byte order marks and trailing whitespace, normalizes mixed line endings, and ensures a single final newline. These rules skip story libraries and archived references.

To enable [hk](https://hk.jdx.dev/) for this clone, run `mise exec -- hk install --mise`. The pre-commit hook checks staged files and stages automatic fixes.

`build` and `build-private` remain aliases for the corresponding generation tasks. A distribution build stages the preview and the site in the chosen library and installs them after all formats succeed.

To preview just one author or story, pass its directory. A partial preview replaces the **entire** generated catalog with that selection. Run a full build before committing generated changes.

```sh
mise run generate stories/source/lovecraft-h-p/the-tomb
```

Publishing and integration tests keep temporary files in the Git-ignored `.build/` directory at the project root. Each run cleans up its own subdirectory.

Each story in `stories/generated/<author>/<story>/` has five format directories:

| Directory | Contents |
| --- | --- |
| `epub/` | Unpacked EPUB sources |
| `pdf/` | Git-ignored PDFs named `<story>-a4.pdf`, `<story>-a5.pdf`, `<story>-us-letter.pdf`, and `<story>-us-statement.pdf` |
| `markdown/` | CommonMark download, `<story>.md` |
| `web/` | Story page, `index.html` |
| `html/` | Standalone HTML download, `<story>.html` |

`mise run dist` uses the same layout in `stories/.dist/`, with a packaged `<story>.epub` in `epub/`.

To refresh individual downloads in both `generated/` and `.dist/` without replacing the rest of the catalog:

```sh
mise run generate stories/source/lovecraft-h-p/the-tomb --format epub
mise run generate stories/source/lovecraft-h-p/the-tomb --format pdf --paper A5
mise run generate stories/source/lovecraft-h-p/the-tomb --format pdf --paper US-Letter
mise run generate stories/source/lovecraft-h-p/the-tomb --format pdf --paper US-Statement
```

US Statement (Half Letter) measures 5.5 × 8.5 inches. Omit `--paper` to compile all four sizes. The EPUB command also refreshes the book’s unpacked review files. PDF production goes straight through Pandoc’s Typst engine, so there is no tracked intermediate `story.typ`.

## Editing stories

Each library contains `source/<author>/<story>/<story>.md` and an adjacent `book.yaml`. Use lowercase hyphenated directory names. The final two names determine the output path. For example:

```yaml
title: The Tomb
author: H. P. Lovecraft
published: 1922
language: en
```

Language defaults to English. Add `cover.png` for the EPUB cover and `editorial.md` for additional EPUB front matter. The standalone HTML file at `html/<story>.html` contains the title, byline, prose, and inline CSS. Standalone HTML and PDF editions end with a link to the Eldritch Press home page.

Edit `templates/story.md` to change the layout of Markdown downloads. Pandoc fills in `$title$` and `$author$` from `book.yaml` and converts the story from Pandoc Markdown to CommonMark at `$body$`. Verse uses hard line breaks, and scene and chapter breaks become thematic breaks. The template ends with a link to the Eldritch Press home page.

The importer leaves the original HTML untouched. Review the draft for decorative images or other source-specific markup. Keep ordinary paragraphs on one line. Pandoc converts typographic punctuation to Markdown shorthand on import and restores it when publishing.

Use a line block for verse. Prefix each line with `|` and a space, then add any indentation you want to keep. For quoted verse, retain the blockquote marker too.

```markdown
> | First line
> |     Indented line
>
> | Next stanza
```

### Scene and chapter breaks

Use `* * *` on its own line for a scene break. To start a new EPUB section at that same ornament, put an empty `chapter-break` block between paragraphs instead.

```markdown
The previous section ends here.

::: chapter-break
:::

The next section begins here.
```

Both markers display as ∗ ∗ ∗ in all editions. In the EPUB, each `chapter-break` starts a separate file. The table of contents labels the unnamed sections “Section 1”, “Section 2”, and so on. Use a level-one heading such as `# The Crossing` for a visible, named chapter.

## Private books

The parent repository ignores `private/`. Clone a separate private repository there or initialize one with `git init private`. Create `private/source/` with the same structure as the public library and ignore `.dist/` and `generated/**/*.pdf` inside the private repository. Track the sources and generated previews independently with Git.

```sh
mise run generate-private
mise run dist-private
git -C private status
```

`generate`, `dist`, and `open` also accept an arbitrary library root. For example, run `mise run dist stories-private` and then `mise run open stories-private`. Keep private books outside `stories/source/`, which is searched recursively for `book.yaml`.

## Publishing code

- `scripts/publish.zsh` discovers stories, stages output, runs Pandoc and Prettier, and installs completed publications.
- `scripts/lua/story.lua` gives Pandoc validated book metadata and adds the EPUB front matter. `scripts/lua/epub.lua` adds the reading landmark and extracts the exact archive contents for review. `scripts/lua/catalog.lua` groups the selected stories by author.
- `templates/` contains the Pandoc templates and Prettier settings. `styles/` contains the web, standalone, and EPUB stylesheets.
