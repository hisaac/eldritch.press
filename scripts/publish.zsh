#!/usr/bin/env zsh
# Run from the repository root through Mise.
set -eu
setopt pipefail

main() {
	# Zsh makes these locals available to the helpers called below.
	local mode directory='' format=html library selected metadata generated site
	local -a papers books keys
	local -x CATALOG
	local -x SOURCE_DATE_EPOCH=1798675200  # Reproducible EPUB revision timestamp, 2026-12-31 UTC.

	parse_arguments "$@"
	resolve_library "$directory"
	discover_books "$selected"

	prepare_staging
	trap cleanup EXIT ZERR
	trap 'exit 1' INT TERM HUP

	for metadata in "${books[@]}"; do
		generate_story "$metadata"
	done

	if [[ $format = html ]]; then
		write_catalog
		install_site
	else
		install_downloads
	fi
	installed=1
}

fail() {
	print -u2 -r -- "$*"
	exit 1
}

parse_arguments() {
	papers=(a4 a5 us-letter us-statement a4-booklet us-letter-booklet)
	mode=${1:-}
	[[ -n $mode ]] || fail "Expected generate or dist"
	shift

	while (( $# )); do
		case $1 in
			--format)
				format=${2:?Expected html, epub or pdf}
				shift
				;;
			--paper)
				[[ -n ${2:-} ]] || fail "Expected A4, A5, US-Letter, US-Statement, A4-Booklet, or US-Letter-Booklet"
				papers=(${2:l})
				shift
				;;
			-*) fail "Unknown option: $1" ;;
			*)
				[[ -z $directory ]] || fail "Expected one directory"
				directory=$1
				;;
		esac
		shift
	done

	[[ $format = (html|pdf|epub) ]] || fail "Unknown format: $format"
	if (( $#papers == 1 )); then
		[[ $format = pdf && $papers[1] = (a4|a5|us-letter|us-statement|a4-booklet|us-letter-booklet) ]] || fail "Use --paper A4, A5, US-Letter, US-Statement, A4-Booklet, or US-Letter-Booklet with --format pdf"
	fi
	[[ $mode = generate || ( $mode = dist && $format = html ) ]] || fail "Expected generate or dist"
	directory=${directory:-stories}
}

resolve_library() {
	local directory=$1 source_root tree
	[[ -d $directory ]] || fail "Not a directory: $directory"
	selected=${directory:a}
	[[ ! -L $selected ]] || fail "Refusing a symlink as the selection"
	if [[ -d $selected/source ]]; then
		library=$selected
		selected=$library/source
	else
		[[ $mode = generate ]] || fail "dist requires a library root"
		source_root=$selected
		while [[ ${source_root:t} != source ]]; do
			[[ $source_root != / ]] || fail "Expected a library root or directory under source/"
			source_root=${source_root:h}
		done
		library=${source_root:h}
	fi
	library=${library:A}
	for tree in source generated .dist; do
		[[ ! -L $library/$tree ]] || fail "Refusing linked library directory: $library/$tree"
	done
	selected=${selected:A}
	[[ $selected = "$library/source" || $selected = "$library/source/"* ]] || fail "Selection outside library"
}

discover_books() {
	local selected=$1
	books=("$selected"/**/book.yaml(N.))
	(( $#books )) || fail "No book.yaml files under $selected"
}

prepare_staging() {
	# Cleanup can run after main returns, so keep its state at script scope.
	typeset -ga targets=()
	typeset -g installed=0 work
	mkdir -p .build
	work=$(mktemp -d "$PWD/.build/.publish.XXXXXXXX")
	generated=$work/generated
	site=$work/dist
	CATALOG=$work/books.jsonl
	mkdir "$generated" "$site" || { cleanup; exit 1; }
}

generate_story() {
	local metadata=$1
	local folder=${metadata:h}
	local slug=${folder:t}
	local key=${folder:h:t}/$slug
	local md=$folder/$slug.md
	local -a common=(--from=markdown --wrap=none --lua-filter="$PWD/scripts/lua/story.lua")
	local -x BOOK

	[[ -f $md ]] || fail "Missing story: $md"
	[[ $key =~ '^[a-z0-9-]+/[a-z0-9-]+$' ]] || fail "Expected lowercase hyphenated author/story paths: $key"
	[[ ! -d $site/$key ]] || fail "Duplicate output path: $key"
	mkdir -p "$site/$key"
	keys+=("$key")

	print -r -- "Generating $key"
	BOOK=$(KEY=$key yq --exit-status --output-format=json --indent 0 \
		'select((.published | tag) == "!!int") | .key = strenv(KEY)' "$metadata") || fail "Expected an integer published year in $metadata"
	print -r -- "$BOOK" >> "$CATALOG"

	if [[ $format = html ]]; then write_web; fi
	if [[ $format != pdf ]]; then write_epub; fi
	if [[ $format != epub ]]; then write_pdfs; fi
}

# The staging tree is Git-ignored, but its generated HTML needs formatting.
format_files() {
	prettier --config templates/.prettierrc.yaml --no-editorconfig --ignore-path /dev/null \
		--write --log-level warn "$@"
}

# Each writer reads the Markdown directly. No HTML round trip for print or EPUB.
write_web() {
	local output=$generated/$key
	local downloads="../../../../.dist/$key"
	local -a options=(--to=html5 --template=templates/story.html --variable="slug:$slug")
	if [[ $library = "${PWD:A}/stories" ]]; then
		options+=(--variable=public-domain)
	fi
	mkdir -p "$output"/{web,html,markdown}
	pandoc "$md" "${common[@]}" --to=commonmark --template=templates/story.md --output="$output/markdown/$slug.md"
	pandoc "$md" "${common[@]}" "${options[@]}" --variable="downloads:$downloads" --output="$output/web/index.html"
	pandoc "$md" "${common[@]}" "${options[@]}" --variable="offline:$(<styles/standalone.css)" --output="$output/html/$slug.html"
	format_files "$output/web/index.html" "$output/html/$slug.html"
	if [[ $mode = dist ]]; then
		cp -R "$output"/{web,html,markdown} "$site/$key/"
		# Only the packaged EPUB link changes in the distribution.
		local page=$(<"$output/web/index.html")
		local header=${page%%</header>*}
		print -r -- "${header//"$downloads"/..}${page#"$header"}" > "$site/$key/web/index.html"
	fi
}

write_epub() {
	local tree=$generated/$key/epub
	local -a options=() archive=()
	mkdir -p "$tree"
	if [[ -f $folder/cover.png ]]; then options+=(--epub-cover-image="$folder/cover.png"); fi
	pandoc "$md" "${common[@]}" --to=epub3 --split-level=2 --css=styles/ebook.css "${options[@]}" --output="$work/raw.epub"
	if [[ $mode = dist || $format = epub ]]; then
		mkdir -p "$site/$key/epub"
		archive=("$site/$key/epub/$slug.epub")
	fi
	pandoc lua scripts/lua/epub.lua "$work/raw.epub" "$tree" "${archive[@]}"
}

# Pandoc writes temporary Typst files in its working directory.
write_pdfs() (
	local booklet=$PWD/templates/booklet.typ
	local paper pdf_dir=$generated/$key/pdf template=$PWD/templates/story.typst
	cd "$work"
	mkdir -p "$pdf_dir"
	for paper in "${papers[@]}"; do
		if [[ $paper = *-booklet ]]; then
			write_booklet "${paper%-booklet}" "$pdf_dir/$slug-$paper.pdf"
			continue
		fi
		pandoc "$md" "${common[@]}" --template="$template" --pdf-engine=typst \
			--pdf-engine-opt="--input=paper=$paper" --output="$pdf_dir/$slug-$paper.pdf"
	done
	if [[ $mode = dist || $format = pdf ]]; then cp -R "$pdf_dir" "$site/$key/pdf"; fi
)

# Lay out the story at the folded size before pairing pages on each sheet.
write_booklet() {
	local sheet=$1 output=$2 count
	local -a options=(--input="sheet=$sheet")
	local dir=$work/$key/$sheet
	mkdir -p "$dir"
	cp "$booklet" "${booklet:h}/qr-code.svg" "$dir/"
	if [[ -f $folder/cover.png ]]; then
		cp "$folder/cover.png" "$dir/cover.png"
		options+=(--input=cover=cover.png)
	fi
	pandoc "$md" "${common[@]}" --to=typst --template="$template" --output="$dir/body.typ"
	typst compile "${options[@]}" "$dir/body.typ" "$dir/body.pdf"
	count=$(typst eval "${options[@]}" --in "$dir/body.typ" 'query(<story-pages>).first().value')
	typst compile "${options[@]}" --input="pages=$count" --input="book=$BOOK" "$dir/booklet.typ" "$output"
}

write_catalog() {
	pandoc --from=markdown --to=html5 --wrap=none --template=templates/index.html \
		--lua-filter=scripts/lua/catalog.lua --output="$generated/index.html" </dev/null
	cp styles/story.css "$generated/"
	format_files "$generated/index.html" "$generated/story.css"
	if [[ $mode = dist ]]; then cp "$generated"/{index.html,story.css} "$site/"; fi
}

install_site() {
	install_output "$generated" "$library/generated"
	if [[ $mode = dist ]]; then install_output "$site" "$library/.dist"; fi
}

install_downloads() {
	local key file
	for key in "${keys[@]}"; do
		if [[ $format = epub ]]; then
			install_output "$generated/$key/epub" "$library/generated/$key/epub"
		else
			for file in "$generated/$key/pdf"/*.pdf; do
				install_output "$file" "$library/generated/$key/pdf/${file:t}"
			done
		fi
		for file in "$site/$key"/**/*(.); do
			install_output "$file" "$library/.dist/${file#$site/}"
		done
	done
}

install_output() {
	local staged=$1 target=$2
	[[ ${target:A} = "$target" ]] || fail "Refusing linked output path: $target"
	mkdir -p "${target:h}"
	if [[ -e $target ]]; then mv "$target" "$work/old-$(($#targets + 1))"; fi
	targets+=("$target")
	mv "$staged" "$target"
}

# Undo installed paths in reverse order on failure. Keep the staging directory
# if recovery itself fails so that the original files can still be retrieved.
cleanup() {
	trap - EXIT ZERR
	local n target
	if (( ! installed )); then
		for (( n = $#targets; n > 0; n-- )); do
			target=$targets[n]
			if [[ -e $target ]]; then mv "$target" "$work/failed-$n" || return 1; fi
			if [[ -e $work/old-$n ]]; then mv "$work/old-$n" "$target" || return 1; fi
		done
	fi
	rm -rf -- "$work"
}

if [[ $ZSH_EVAL_CONTEXT == toplevel ]]; then
	main "$@"
fi
