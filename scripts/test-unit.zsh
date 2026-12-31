#!/usr/bin/env zsh
set -eu
source scripts/publish.zsh

test_defaults() {
	local mode directory='' format=html
	local -a papers
	parse_arguments generate
	[[ "${papers[*]}" == "a4 a5 us-letter us-statement a4-booklet us-letter-booklet" ]] || fail "Default paper sizes"
	[[ $mode == generate && $directory == stories ]] || fail "Default selection"
}

test_pdf_options() {
	local mode directory='' format=html
	local -a papers
	parse_arguments generate "my library" --format pdf --paper A5
	[[ $directory == "my library" && $format == pdf && $#papers == 1 && $papers[1] == a5 ]] ||
		fail "PDF selection"
}

expect_invalid() {
	local mode directory='' format=html
	local -a papers
	if (parse_arguments "$@") 2>/dev/null; then
		fail "Unexpectedly accepted: $*"
	fi
}

test_defaults
test_pdf_options
expect_invalid generate --paper A5
expect_invalid generate --format pdf --paper A3
expect_invalid generate --format pdf --paper ""
expect_invalid dist --format epub
expect_invalid generate first second
print 'Unit tests passed.'
