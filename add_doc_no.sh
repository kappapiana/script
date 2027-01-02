#!/usr/bin/env bash


# Creates a PDF with overlaying something on the first page
# REQUIRES pdftk
# usage: you create an overlay one-pager PDF (such as "document_no1.pdf")
# Then you pass the original document and this document as script variables

pdftkpath=$(command -v pdftk)

#checking if variables are all filled in

echo "+*******"
if [ "$2" = "" ]; then

	echo ""
	echo "|"
	echo "| missing variable (2 required)"
	echo "|"
	echo "| usage: [scriptname] [original filename] [overlay filename] "
	echo "|"
	echo "+******"
	echo ""

else

if [ -z "$pdftkpath" ]; then
	echo "pdftk is not installed" >&2
	exit 1
fi

PAGES=$("$pdftkpath" "$1" dump_data | awk '/^NumberOfPages:/ {print $2}')
if [ -z "$PAGES" ]; then
	echo "cannot read the number of pages of $1" >&2
	exit 1
fi

# private temporary directory, removed on exit
tmpdir=$(mktemp -d) || exit 1
trap 'rm -rf "$tmpdir"' EXIT

# a one-page document has no pages 2 onwards
rest=()
[ "$PAGES" -gt 1 ] && rest=("B2-$PAGES")

echo ""
echo "your document appears to be $PAGES pages long"
echo ""

"$pdftkpath" "$2".pdf multibackground "$1" output "$tmpdir/temp.pdf" || exit 1

"$pdftkpath" A="$tmpdir/temp.pdf" B="$1" cat A1 "${rest[@]}" output "$1_final".pdf || exit 1

echo ""
echo "----"
echo ""
echo "$1_final.pdf successfully created"

fi
