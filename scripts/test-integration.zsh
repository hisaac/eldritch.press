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

Another scene.' > "$1/${1:t}.md"
}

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
story "$private/source/writer/night" Secret
print 'language: fr' >> "$folder/book.yaml"
print 'An *edition* note.' > "$folder/editorial.md"
"${publish[@]}" generate "$public"
gen=$public/generated
dist=$public/.dist
key=writer/night
[[ ! -e $dist ]] || fail 'generate created a distribution'
contains "$gen/$key/markdown/night.md" '**by Fictional Writer**'
for paper in a4 a5 us-letter us-statement; do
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
for paper in a4 a5 us-letter us-statement; do
	contains "$dist/$key/web/index.html" "../pdf/night-$paper.pdf"
	cmp "$gen/$key/pdf/night-$paper.pdf" "$dist/$key/pdf/night-$paper.pdf"
	[[ $(head -c 5 "$dist/$key/pdf/night-$paper.pdf") = '%PDF-' ]] || fail 'Bad PDF'
done

epub=$tmp/epub/EPUB
contains "$epub/nav.xhtml" 'ch002.xhtml#story">Section 1</a>'
contains "$epub/nav.xhtml" 'ch003.xhtml#story-2">Section 2</a>'
contains "$epub/nav.xhtml" 'A named chapter</a>'
contains "$epub/toc.ncx" '<text>Section 2</text>'
contains "$epub/text/ch002.xhtml" 'Another scene.'
contains "$epub/text/ch003.xhtml" '∗ ∗ ∗'
contains "$epub/text/ch003.xhtml" 'Second section.'
contains "$epub/text/ch004.xhtml" 'Last scene.'
[[ ! -e $gen/writer/apple/epub/EPUB/text/ch003.xhtml ]] || fail 'Ordinary scene break split the EPUB'

cp -R "$dist" "$tmp/downloads"
"${publish[@]}" dist "$private"
contains "$private/.dist/index.html" Secret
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
for invalid in 'published: "1910"' 'published: true' 'published: 1910.2' 'title: ""' 'author: false'; do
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
cmp "$dist/$key/pdf/night-a4.pdf" "$tmp/downloads/$key/pdf/night-a4.pdf"
"${publish[@]}" generate "$folder"
[[ ! -e $gen/writer/apple ]] || fail 'Stale preview'
print 'Publishing tests passed.'
