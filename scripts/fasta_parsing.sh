#!/bin/bash -
# shellcheck disable=SC2015

## Print a header
SCRIPT_NAME="fasta parsing"
line=$(printf "%76s\n" " " | tr " " "-")
printf "# %s %s\n" "${line:${#SCRIPT_NAME}}" "${SCRIPT_NAME}"

## Declare a color code for test results
RED="\033[1;31m"
GREEN="\033[1;32m"
NO_COLOR="\033[0m"

failure () {
    printf "%bFAIL%b: %s\n" "${RED}" "${NO_COLOR}" "${1}"
    exit 1
}

success () {
    printf "%bPASS%b: %s\n" "${GREEN}" "${NO_COLOR}" "${1}"
}

## use the first binary in $PATH by default, unless user wants
## to test another binary
VSEARCH=$(which vsearch 2> /dev/null)
[[ "${1}" ]] && VSEARCH="${1}"

DESCRIPTION="check if vsearch is executable"
[[ -x "${VSEARCH}" ]] && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"



#*****************************************************************************#
#                                                                             #
#           Comment and blank lines before the first FASTA record             #
#                                                                             #
#*****************************************************************************#

## In the original Pearson/Lipman FASTA format, lines starting with ';'
## are comments. FAIR-bioHeaders
## (https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification)
## uses them to place file-level metadata before the first record.
## vsearch skips the ';' lines that come before the first '>', and the
## blank lines (LF or CRLF) mixed in with them. An input whose first
## line is blank is still rejected (see the "rejects non-fasta input"
## tests of the dereplication commands). After the first header,
## nothing changes.

DESCRIPTION="fasta parsing: leading ';' comment lines are skipped"
printf ";comment 1\n;comment 2\n>s\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: blank lines mixed with leading comment lines are skipped"
printf ";comment 1\n\n;comment 2\n\n>s\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: leading comment and blank lines with CRLF are skipped"
printf ";comment\r\n\r\n>s\r\nACGT\r\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a '>' inside a leading comment is not a header"
printf ";a > b\n;>not_a_header\n>s\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a leading comment longer than the read buffer is skipped"
(printf ";" ; head -c 100000 /dev/zero | tr '\0' 'x' ; printf "\n>s\nACGT\n") | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: an input with only comment lines has no sequences"
printf ";comment 1\n;comment 2\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    grep -q "." && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"

DESCRIPTION="fasta parsing: an input with only comment lines is not an error"
printf ";comment 1\n;comment 2" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

## (the ';' line used to be read as sequence, the ';' stripped with a
## warning: ACGTNACGT; comment lines are now skipped inside records too)
DESCRIPTION="fasta parsing: a ';' line after the first header is a comment"
printf ">s\nACGT\n;N\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - 2> /dev/null | \
    tr '\n' ' ' | \
    grep -qx ">s ACGTACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: line numbers count the leading comment lines"
printf ";comment 1\n\n>s\nAC-GT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -qx "Fatal error: Illegal sequence character '-' on line 4 of FASTA file" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: leading comment lines are skipped in a gzip file"
TMP=$(mktemp)
printf ";comment\n>s\nACGT\n" | gzip > "${TMP}"
"${VSEARCH}" \
    --fastx_uniques "${TMP}" \
    --quiet \
    --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${TMP}"

DESCRIPTION="fasta parsing: leading comment lines are skipped in a bzip2 file"
TMP=$(mktemp)
printf ";comment\n>s\nACGT\n" | bzip2 > "${TMP}"
"${VSEARCH}" \
    --fastx_uniques "${TMP}" \
    --quiet \
    --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${TMP}"

DESCRIPTION="fasta parsing: leading comment lines are skipped in gzip-compressed stdin"
printf ";comment\n>s\nACGT\n" | \
    gzip | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --gzip_decompress \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: leading comment lines are skipped in bzip2-compressed stdin"
printf ";comment\n>s\nACGT\n" | \
    bzip2 | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --bzip2_decompress \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: leading comment lines are skipped in a process substitution"
"${VSEARCH}" \
    --fastx_uniques <(printf ";comment\n>s\nACGT\n") \
    --quiet \
    --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: leading comment lines are skipped in a database file"
printf ">q\nACGTACGTACGT\n" | \
    "${VSEARCH}" \
        --usearch_global - \
        --db <(printf ";comment\n\n>t\nACGTACGTACGT\n") \
        --id 1.0 \
        --minseqlength 1 \
        --quiet \
        --userfields query+target \
        --userout - | \
    grep -qx "q	t" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a fastq file preceded by ';' lines is rejected"
printf ";comment\n@s\nACGT\n+\nIIII\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastqout /dev/null 2>&1 | \
    grep -qx "Fatal error: File type not recognized." && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a fastq file is read as before"
printf "@s\nACGT\n+\nIIII\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastqout - | \
    tr '\n' ' ' | \
    grep -qx "@s ACGT + IIII " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a lone carriage return before the first record is rejected"
printf "\r>s\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -qx "Fatal error: File type not recognized." && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: an input starting with a blank line is still rejected"
printf "\n;comment\n>s\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -qx "Fatal error: File type not recognized." && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a lone carriage return after a comment line is rejected"
printf ";comment\n\r>s\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -qx "Fatal error: File type not recognized." && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

## a file with classic Mac OS line ends (CR alone) has no LF: its
## leading ';' line must not swallow the whole file as one comment
DESCRIPTION="fasta parsing: a lone carriage return in a leading comment line is rejected"
printf ";comment\r>s\rACGT\r" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -qx "Fatal error: File type not recognized." && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a lone carriage return ending a comment-only input is rejected"
printf ";comment\r" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -qx "Fatal error: File type not recognized." && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: leading lines that are neither comments nor blank are rejected"
printf " ;indented\n>s\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -qx "Fatal error: File type not recognized." && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"


#*****************************************************************************#
#                                                                             #
#                   Comment lines inside FASTA records                        #
#                                                                             #
#*****************************************************************************#

DESCRIPTION="fasta parsing: a comment line right after a header is skipped"
printf ">s\n;comment\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a comment line between two records is skipped"
printf ">s1\nACGT\n;comment\n>s2\nGGGG\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s1 ACGT >s2 GGGG " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a comment line ending the input without a newline is skipped"
printf ">s\nACGT\n;comment" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a comment line inside a record raises no warning"
printf ">s\nACGT\n;comment\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -q "." && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a CRLF comment line inside a record is skipped"
printf ">s\r\nACGT\r\n;comment\r\nACGT\r\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGTACGT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: a comment inside a record longer than the read buffer is skipped"
## (filled with A: a comment read as sequence would add 100,000 bases)
(printf ">s\nACGT\n;" ; head -c 100000 /dev/zero | tr '\0' 'A' ; printf "\nTTTT\n") | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout - | \
    tr '\n' ' ' | \
    grep -qx ">s ACGTTTTT " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: line numbers count the comment lines inside a record"
printf ">s\nACGT\n;comment\nAC-GT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -qx "Fatal error: Illegal sequence character '-' on line 4 of FASTA file" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: line numbers before a comment line inside a record are unchanged"
printf ">s\nAC-GT\n;comment\nACGT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -qx "Fatal error: Illegal sequence character '-' on line 2 of FASTA file" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

## a ';' that does not start a line is stripped with a warning, as before
DESCRIPTION="fasta parsing: a ';' inside a sequence line is not a comment"
printf ">s\nAC;GT\n" | \
    "${VSEARCH}" \
        --fastx_uniques - \
        --quiet \
        --fastaout /dev/null 2>&1 | \
    grep -qx "WARNING: 1 invalid characters stripped from FASTA file: ;(1)" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

DESCRIPTION="fasta parsing: comment lines inside a record are skipped in a database file"
printf ">q\nACGTACGTACGT\n" | \
    "${VSEARCH}" \
        --usearch_global - \
        --db <(printf ">t\nACGTAC\n;comment\nGTACGT\n") \
        --id 1.0 \
        --minseqlength 1 \
        --quiet \
        --userfields query+target \
        --userout - | \
    grep -qx "q	t" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"

## Phred 26 is ';' in the usual offset 33: fastq has no comment lines
DESCRIPTION="fasta parsing: a fastq quality line starting with ';' is quality data"
printf "@s\nACGT\n+\n;;;;\n" | \
    "${VSEARCH}" \
        --fastx_filter - \
        --quiet \
        --fastqout - | \
    tr '\n' ' ' | \
    grep -qx "@s ACGT + ;;;; " && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"


exit 0
