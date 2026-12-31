#!/usr/bin/env zsh
# Exercise the real commands against isolated, fictional libraries.
set -eu
setopt pipefail
mkdir -p .build
tmp=$(mktemp -d "$PWD/.build/test.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT ZERR
publish=(zsh scripts/publish.zsh)
fail() { print -u2 -r -- "Test failed: $*"; exit 1; }
contains() { grep -Fq -- "$2" "$1" || fail "$1 lacks $2"; }
reject() {
	if "$@" >"$tmp/log" 2>&1; then fail "Unexpected success: $*"; fi
}
story() {
	mkdir -p "$1"
	print -r -- "title: $2
author: Fictional Writer
published: 1910" > "$1/book.yaml"
	print -r -- '"Wait..." she said---then *left*.

> | First line
> |     Second line

* * *

Another scene.

> ::: {align="right"}
> Yours truly,\
> *A. Reader*
> :::' > "$1/${1:t}.md"
}

# Check physical sheet sides, including a completely blank reverse for a short story.
cp templates/booklet.typ templates/qr-code.svg "$tmp/"
print -r -- '#for n in range(13) { [Page #n]; pagebreak(weak: true) }' > "$tmp/body.typ"
typst compile "$tmp/body.typ" "$tmp/body.pdf"
layout() {
	typst eval --in "$tmp/booklet.typ" --input="sheet=$1" --input="pages=$2" \
		'--input=book={"title":"Night","author":"Writer"}' \
		'query(<panel>).map(p => (p.location().page(), p.value))'
}
[[ $(layout us-letter 13) = '[[1,16],[1,1],[2,2],[2,15],[3,14],[3,3],[4,4],[4,13],[5,12],[5,5],[6,6],[6,11],[7,10],[7,7],[8,8],[8,9]]' ]] || fail 'Letter booklet order'
[[ $(layout a4 2) = '[[1,8],[1,1],[2,2],[2,7],[3,6],[3,3],[4,4],[4,5]]' ]] || fail 'A4 booklet padding'

colophon_pages() {
	typst eval --in "$tmp/booklet.typ" --input=sheet=us-letter --input=pages=13 --input="book=$1" \
		'query(<colophon>).map(c => c.location().page())'
}
[[ $(colophon_pages '{"title":"Night","author":"Writer"}') = '[]' ]] || fail 'Unexpected colophon'
[[ $(colophon_pages '{"title":"Night","author":"Writer","published":1910,"catalog":"EP-042","edition":"2026-11"}') = '[2]' ]] || fail 'Missing inside cover colophon'

public="$tmp/test library"
private=$tmp/private
folder=$public/source/writer/night
print -r -- '<p>A <em>quiet</em>
room &amp; a bell.</p>' > "$tmp/input.html"
draft=$(mise run import-html "$tmp/input.html")
[[ $draft = 'A *quiet* room & a bell.' ]] || fail 'HTML import'

story "$folder" 'Night & Day'
cat >> "$folder/night.md" <<'EOF'

::: chapter-break
:::

Second section.

# A named chapter

Last scene.
EOF
story "$public/source/writer/apple" Apple
story "$private/source/writer/chapters" Adventure
print -r -- '## I.

Opening scene.

## II.

Closing scene.' > "$private/source/writer/chapters/chapters.md"
story "$private/source/writer/night" Secret
cat >> "$private/source/writer/night/night.md" <<'EOF'

## I.

First chapter.

### A detail

Still in the first chapter.

## II.

Second chapter.
EOF
print 'catalog: EP-042
publication: The Evening & Morning Review
issue: January
source_url: https://example.org/fiction/night?a=1&b=2
edition: "2026-11"
language: fr' >> "$folder/book.yaml"
# H2 starts a page in print while H3 stays with the surrounding text.
BOOK='{"title":"Secret","author":"Writer","published":1910}' \
	pandoc "$private/source/writer/night/night.md" --from=markdown --to=typst \
	--lua-filter=scripts/lua/story.lua --template=templates/story.typst --output="$tmp/story.typ"
contains "$tmp/story.typ" '#block(width: 100%, breakable: false)'
contains "$tmp/story.typ" '#set align(right)'
pages=$(typst eval --in "$tmp/story.typ" 'query(heading).map(h => h.location().page())')
[[ $pages = '[2,2,3]' ]] || fail "Unexpected heading pages: $pages"
if grep -Fq 'First published' "$tmp/story.typ"; then fail 'Publication repeated on title page'; fi
for sheet in a4 us-letter; do
	pages=$(typst eval --input="sheet=$sheet" --in "$tmp/story.typ" 'query(heading).map(h => h.location().page())')
	[[ $pages = '[3,3,4]' ]] || fail "Unexpected $sheet booklet heading pages: $pages"
done
print 'An *edition* note.' > "$folder/editorial.md"
"${publish[@]}" generate "$public"
gen=$public/generated
dist=$public/.dist
key=writer/night
[[ ! -e $dist ]] || fail 'generate created a distribution'
contains "$gen/$key/markdown/night.md" '**by Fictional Writer**'
for paper in a4 a5 us-letter us-statement a4-booklet us-letter-booklet; do
	contains "$gen/$key/web/index.html" "../pdf/night-$paper.pdf"
	[[ -s $gen/$key/pdf/night-$paper.pdf ]] || fail "Missing $paper preview"
done
contains "$gen/$key/web/index.html" '../../../../.dist/writer/night/epub/night.epub'
contains "$gen/$key/web/index.html" 'download>PDF (US Letter)</a>'
contains "$gen/$key/web/index.html" 'download>PDF (US Statement)</a>'
[[ $(<"$gen/$key/web/index.html") = *'<header>'*'❦'*'</header>'* ]] || fail 'Missing header ornament'
contains "$gen/$key/web/index.html" '“Wait…” she said—then <em>left</em>.'
contains "$gen/$key/web/index.html" 'class="line-block"'
contains "$gen/$key/web/index.html" '<footer>'
contains "$gen/$key/web/index.html" 'href="../../../index.html">Back to all stories</a>'
for page in "$gen/$key/web/index.html" "$gen/$key/html/night.html"; do
	contains "$page" '<b>by Fictional Writer</b>'
	[[ $(grep -Fc 'role="separator"' "$page") == 2 ]] || fail 'Expected both scene breaks'
	[[ $(grep -Fc '∗ ∗ ∗' "$page") == 2 ]] || fail 'Expected only the two story dinkuses'
	contains "$page" 'A named chapter'
	contains "$page" '<div data-align="right">'
	contains "$page" '<em>A. Reader</em>'
done
contains "$gen/$key/web/index.html" '<html lang="fr">'
contains "$gen/writer/apple/web/index.html" '<html lang="en">'
contains "$gen/$key/html/night.html" '<style>'
contains "$gen/$key/html/night.html" '<footer>'
contains "$gen/$key/html/night.html" '<a href="https://eldritch.press/">Eldritch Press</a>'
if grep -Eq '<header>|<link |href="\.\./' "$gen/$key/html/night.html"; then fail 'Standalone page depends on site'; fi
contains "$gen/index.html" '<h1><a href="./index.html">Eldritch Press</a></h1>'
contains "$gen/index.html" 'Night &amp; Day</a> <time>1910</time>'
contains "$gen/$key/web/index.html" '<h1><a href="../../../index.html">Eldritch Press</a></h1>'
[[ $(<"$gen/index.html") = *Apple*'Night &amp; Day'* ]] || fail 'Wrong catalog order or escaping'
cp -R "$gen" "$tmp/preview"
"${publish[@]}" dist "$public"
mkdir "$tmp/bin"
cat > "$tmp/bin/open" <<'SH'
#!/bin/sh
[ "$#" = 2 ] && [ "$1" = -- ] || exit 1
echo "$2"
SH
chmod +x "$tmp/bin/open"
opened=$(PATH="$tmp/bin:$PATH" mise run open "$public")
[[ $opened = "$dist/index.html" ]] || fail 'Wrong library catalog'
PATH="$tmp/bin:$PATH" reject mise run open "$tmp/unbuilt"
contains "$tmp/log" 'mise run dist'
diff -r "$tmp/preview" "$gen"
for root in "$gen" "$dist"; do
	contains "$root/$key/web/index.html" 'href="../markdown/night.md" download'
	contains "$root/$key/web/index.html" 'href="../html/night.html" download'
	[[ ! -e $root/$key/web/download ]] || fail 'Unexpected nested download directory'
done
cmp "$gen/$key/markdown/night.md" "$dist/$key/markdown/night.md"
rendered="$tmp/commonmark.html"
pandoc --from=commonmark --to=html5 --wrap=none "$dist/$key/markdown/night.md" --output="$rendered"
contains "$rendered" '<h1>Night &amp; Day</h1>'
contains "$rendered" '<strong>by Fictional Writer</strong>'
contains "$rendered" '“Wait…” she said—then <em>left</em>.'
contains "$rendered" 'First line<br />'
contains "$rendered" 'Second line</p>'
[[ $(grep -Fc '<hr />' "$rendered") == 3 ]] || fail 'Expected scene, chapter, and footer breaks'
contains "$rendered" '<h1>A named chapter</h1>'
contains "$rendered" '<a href="https://eldritch.press/">Eldritch Press</a>'
contains "$dist/$key/web/index.html" '../epub/night.epub'
cmp "$gen/$key/html/night.html" "$dist/$key/html/night.html"
contains "$gen/$key/epub/EPUB/nav.xhtml" 'epub:type="bodymatter"'
contains "$gen/$key/epub/EPUB/text/ch001.xhtml" '<em>edition</em>'
contains "$gen/$key/epub/EPUB/text/ch002.xhtml" 'class="line-block"'
contains "$gen/$key/epub/EPUB/text/ch002.xhtml" 'role="separator"'
contains "$gen/$key/epub/EPUB/text/ch002.xhtml" '∗ ∗ ∗'
archive=$dist/$key/epub/night.epub
unzip -q "$archive" -d "$tmp/epub"
diff -r "$gen/$key/epub" "$tmp/epub"
[[ $(unzip -Z1 "$archive" | sed -n "1p") = mimetype ]] || fail 'EPUB mimetype must be first'
for paper in a4 a5 us-letter us-statement a4-booklet us-letter-booklet; do
	contains "$dist/$key/web/index.html" "../pdf/night-$paper.pdf"
	cmp "$gen/$key/pdf/night-$paper.pdf" "$dist/$key/pdf/night-$paper.pdf"
	[[ $(head -c 5 "$dist/$key/pdf/night-$paper.pdf") = '%PDF-' ]] || fail 'Bad PDF'
done

epub=$tmp/epub/EPUB
opf=$epub/content.opf
front=$epub/text/ch001.xhtml
contains "$opf" '<dc:identifier id="epub-id-1">https://eldritch.press/writer/night/</dc:identifier>'
contains "$opf" '<dc:identifier id="epub-id-2">EP-042</dc:identifier>'
contains "$opf" '<dc:publisher>Eldritch Press</dc:publisher>'
contains "$opf" '<dc:date id="epub-date">2026-11</dc:date>'
[[ $(grep -c '<dc:date' "$opf") == 1 ]] || fail 'Expected one publication date'
contains "$opf" '<dc:source id="original">The Evening &amp; Morning Review, January 1910</dc:source>'
contains "$opf" '<meta refines="#original" property="dcterms:issued">1910-01</meta>'
contains "$opf" '<dc:source>https://example.org/fiction/night?a=1&amp;b=2</dc:source>'
[[ $(<"$opf") = *'idref="ch001_xhtml"'*'idref="title_page_xhtml"'*'idref="ch002_xhtml"'* ]] || fail 'Wrong EPUB reading order'
[[ $(<"$epub/toc.ncx") = *'ch001.xhtml#editorial'*'text/title_page.xhtml'*'ch002.xhtml#story'* ]] || fail 'Wrong NCX order'
contains "$epub/nav.xhtml" 'ch001.xhtml#editorial">Imprint</a>'
contains "$front" '<body epub:type="frontmatter">'
if grep -Eq 'About this edition|<h1>Imprint</h1>' "$front"; then fail 'Visible imprint heading'; fi
contains "$front" 'EP-042'
contains "$front" '<em>Night &amp; Day</em> was first published in the January 1910 issue of <em>The Evening &amp; Morning Review</em>.'
contains "$front" 'This edition published by Eldritch Press in November 2026.'
contains "$front" 'href="https://example.org/fiction/night?a=1&amp;b=2"'
contains "$front" 'href="https://pandoc.org/">Pandoc</a>'
contains "$front" 'href="https://hisaac.net/">Isaac Halvorson</a>'
contains "$front" 'href="https://eldritch.press/">eldritch.press</a>'
[[ $(grep -c '❦' "$front") == 2 ]] || fail 'Missing imprint ornaments'
contains "$epub/text/title_page.xhtml" '<p class="publisher">Eldritch Press</p>'
contains "$epub/text/title_page.xhtml" '<p class="date">2026-11</p>'
for css in "$gen/story.css" "$gen/$key/html/night.html" "$epub/styles/stylesheet1.css"; do
	contains "$css" '[data-align="right"]'
	contains "$css" 'text-align: right;'
done
contains "$epub/text/ch002.xhtml" '<div data-align="right">'
contains "$epub/text/ch002.xhtml" '<em>A. Reader</em>'
contains "$epub/nav.xhtml" 'ch002.xhtml#story">Section 1</a>'
contains "$epub/nav.xhtml" 'ch003.xhtml#story-2">Section 2</a>'
contains "$epub/nav.xhtml" 'A named chapter</a>'
contains "$epub/toc.ncx" '<text>Section 2</text>'
contains "$epub/text/ch002.xhtml" 'id="story-title"'
contains "$epub/text/ch002.xhtml" 'Another scene.'
contains "$epub/text/ch003.xhtml" '∗ ∗ ∗'
contains "$epub/text/ch003.xhtml" 'Second section.'
contains "$epub/text/ch004.xhtml" 'Last scene.'
[[ ! -e $gen/writer/apple/epub/EPUB/text/ch003.xhtml ]] || fail 'Ordinary scene break split the EPUB'

cp -R "$dist" "$tmp/downloads"
"${publish[@]}" dist "$private"
contains "$private/.dist/index.html" Secret
opening=$private/generated/writer/chapters/epub/EPUB
[[ ! -e "$opening/text/ch002.xhtml" ]] || fail 'Redundant EPUB title page'
if grep -Fq ch002 "$opening"/{content.opf,nav.xhtml,toc.ncx}; then fail 'Dangling title page reference'; fi
contains "$opening/nav.xhtml" 'ch003.xhtml#i.">Adventure</a><ol'
contains "$opening/nav.xhtml" 'ch003.xhtml#i." epub:type="bodymatter">Start of story'
contains "$opening/toc.ncx" 'ch003.xhtml#i.'
contains "$opening/text/ch003.xhtml" 'Opening scene.'
chapters=$private/generated/$key/epub/EPUB
contains "$chapters/text/ch001.xhtml" 'Originally published in 1910.'
if grep -Fq 'Eldritch Press' "$chapters/content.opf" "$chapters/text/ch001.xhtml"; then fail 'Uncataloged book branded as Eldritch Press'; fi
contains "$chapters/nav.xhtml" 'ch002.xhtml#story">Secret</a><ol'
contains "$chapters/nav.xhtml" 'ch003.xhtml#i.">I.</a>'
contains "$chapters/nav.xhtml" 'ch004.xhtml#ii.">II.</a>'
contains "$chapters/text/ch003.xhtml" 'First chapter.'
contains "$chapters/text/ch003.xhtml" 'Still in the first chapter.'
contains "$chapters/text/ch004.xhtml" 'Second chapter.'
if grep -Fq 'in the public domain' "$private/.dist/$key/web/index.html"; then fail 'Private story marked public domain'; fi
reject "${publish[@]}" dist "$folder"
reject "${publish[@]}" generate "$gen"
mkdir "$tmp/linked"
ln -s "$public/source" "$tmp/linked/source"
reject "${publish[@]}" generate "$tmp/linked/source/writer/night"
story "$tmp/linked-copy/source/a/writer/night" One
story "$tmp/linked-copy/source/b/writer/night" Two
reject "${publish[@]}" generate "$tmp/linked-copy"
cp "$folder/book.yaml" "$tmp/book.yaml"
cp "$public/source/writer/apple/book.yaml" "$tmp/apple.yaml"
print 'catalog: EP-042
edition: "2026-12"' >> "$public/source/writer/apple/book.yaml"
reject "${publish[@]}" generate "$public"
contains "$tmp/log" 'Duplicate catalog number: EP-042'
cp "$tmp/apple.yaml" "$public/source/writer/apple/book.yaml"
for invalid in 'source_url: file:///story' 'issue: ""' 'publication: false' 'catalog: ELP-042' 'edition: "2026-13"' 'published: "1910"' 'published: true' 'published: 1910.2' 'title: ""' 'author: false'; do
	grep -v "^${invalid%%:*}:" "$tmp/book.yaml" > "$folder/book.yaml"
	print -r -- "$invalid" >> "$folder/book.yaml"
	reject "${publish[@]}" generate "$folder"
done
cp "$tmp/book.yaml" "$folder/book.yaml"
# Force the last directory move to fail after the preview has been installed.
cat > "$tmp/bin/mv" <<'SH'
#!/bin/sh
case "$1" in */.build/.publish.*/dist) dirname "$1" > "$STAGING_LOG"; exit 1 ;; esac
exec /bin/mv "$@"
SH
chmod +x "$tmp/bin/mv"
print 'New text.' >> "$folder/night.md"
STAGING_LOG="$tmp/staging" PATH="$tmp/bin:$PATH" reject "${publish[@]}" dist "$public"
diff -r "$tmp/preview" "$gen"
diff -r "$tmp/downloads" "$dist"
[[ -s $tmp/staging ]] || fail 'Expected staging under .build'
[[ ! -e $(<"$tmp/staging") ]] || fail 'Staging files left behind'

"${publish[@]}" generate "$folder" --format epub
contains "$gen/$key/epub/EPUB/text/ch004.xhtml" 'New text.'
"${publish[@]}" generate "$folder" --format pdf --paper A5
cmp "$gen/$key/pdf/night-a5.pdf" "$dist/$key/pdf/night-a5.pdf"
cmp "$gen/$key/pdf/night-a4.pdf" "$tmp/preview/$key/pdf/night-a4.pdf"
rm "$dist/$key/pdf/night-us-letter.pdf"
"${publish[@]}" generate "$folder" --format pdf --paper US-Letter
[[ -s $dist/$key/pdf/night-us-letter.pdf ]] || fail 'Missing US Letter PDF'
rm "$dist/$key/pdf/night-us-statement.pdf"
"${publish[@]}" generate "$folder" --format pdf --paper US-Statement
[[ -s $dist/$key/pdf/night-us-statement.pdf ]] || fail 'Missing US Statement PDF'
for paper in A4-Booklet US-Letter-Booklet; do
	file=$key/pdf/night-${paper:l}.pdf
	rm "$dist/$file"
	"${publish[@]}" generate "$folder" --format pdf --paper "$paper"
	cmp "$gen/$file" "$dist/$file"
done
cmp "$dist/$key/pdf/night-a4.pdf" "$tmp/downloads/$key/pdf/night-a4.pdf"
"${publish[@]}" generate "$folder"
[[ ! -e $gen/writer/apple ]] || fail 'Stale preview'
print 'Publishing tests passed.'
