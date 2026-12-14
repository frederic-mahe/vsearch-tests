#!/bin/bash -
# shellcheck disable=SC2015

## Print a header
SCRIPT_NAME="sintax"
LINE=$(printf "%76s\n" " " | tr " " "-")
printf "# %s %s\n" "${LINE:${#SCRIPT_NAME}}" "${SCRIPT_NAME}"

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

## valgrind is only useful here if it can actually run the binary under
## test. When it dies before reaching main -- a uprobe on the dynamic
## loader does that, and so does a sanitizer-instrumented binary -- it
## still reports "ERROR SUMMARY: 0 errors" and "in use at exit: 0
## bytes", which would silently turn every valgrind check below into a
## pass. Probe it once here, so those checks are skipped, not passed.
VALGRIND_WORKS=false
if which valgrind > /dev/null 2>&1 ; then
    VALGRIND_PROBE=$(valgrind "${VSEARCH}" --version 2>&1)
    [[ "${VALGRIND_PROBE}" == *"ERROR SUMMARY"* && \
       "${VALGRIND_PROBE}" != *"Process terminating"* ]] && \
        VALGRIND_WORKS=true
    unset VALGRIND_PROBE
fi


#*****************************************************************************#
#                                                                             #
#                           mandatory options                                 #
#                                                                             #
#*****************************************************************************#

## vsearch --sintax fastafile --db fastafile --tabbedout outputfile
## [--sintax_cutoff real] [options]

## test sequences:
## SEQ is a 50-nt sequence producing 43 possible 8-mers (>= 32 = subset_size)
## -> should be classified when it matches the DB
## SHORT is a 37-nt sequence producing 30 possible 8-mers (< 32 = subset_size)
## -> unclassified (too few unique k-mers for bootstrap)
## RCSEQ is the reverse complement of SEQ
## -> used to test minus-strand classification with --strand both

## --sintax is accepted
DESCRIPTION="--sintax is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --sintax reads from stdin (-)
DESCRIPTION="--sintax reads from stdin (-)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --sintax reads from a file
DESCRIPTION="--sintax reads from a file"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
QUERY=$(mktemp)
printf ">q\n%s\n" "${SEQ}" > "${QUERY}"
"${VSEARCH}" \
    --sintax "${QUERY}" \
    --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
    --tabbedout /dev/null \
    --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${QUERY}"
unset SEQ QUERY

## --sintax fails if query file does not exist
DESCRIPTION="--sintax errors if query file does not exist"
"${VSEARCH}" \
    --sintax /no/such/file \
    --db /dev/null \
    --tabbedout /dev/null \
    --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"

## --sintax fails if query file is not readable
DESCRIPTION="--sintax errors if query file is not readable"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
QUERY=$(mktemp)
printf ">q\n%s\n" "${SEQ}" > "${QUERY}"
chmod u-r "${QUERY}"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
"${VSEARCH}" \
    --sintax "${QUERY}" \
    --db "${DB}" \
    --tabbedout /dev/null \
    --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
chmod u+r "${QUERY}" && rm -f "${QUERY}"
unset SEQ QUERY

## --sintax fails without --db
DESCRIPTION="--sintax errors without --db"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
unset SEQ

## --sintax fails without --tabbedout
DESCRIPTION="--sintax errors without --tabbedout"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ

## --db is accepted
DESCRIPTION="--db is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## --db fails if db file does not exist
DESCRIPTION="--db errors if db file does not exist"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db /no/such/file \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
unset SEQ

## --db fails if db file is not readable
DESCRIPTION="--db errors if db file is not readable"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
chmod u-r "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
chmod u+r "${DB}" && rm -f "${DB}"
unset SEQ DB

## --db accepts a UDB format database
DESCRIPTION="--db accepts a UDB format database"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB_FASTA=$(mktemp)
DB_UDB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB_FASTA}"
"${VSEARCH}" \
    --makeudb_usearch "${DB_FASTA}" \
    --output "${DB_UDB}" \
    --quiet 2>/dev/null
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB_UDB}" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB_FASTA}" "${DB_UDB}"
unset SEQ DB_FASTA DB_UDB

## --db with UDB format classifies correctly
DESCRIPTION="--db with UDB format classifies correctly"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB_FASTA=$(mktemp)
DB_UDB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB_FASTA}"
"${VSEARCH}" \
    --makeudb_usearch "${DB_FASTA}" \
    --output "${DB_UDB}" \
    --quiet 2>/dev/null
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB_UDB}" \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 !~ /d:Bacteria/)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB_FASTA}" "${DB_UDB}"
unset SEQ DB_FASTA DB_UDB

## A UDB and the fasta file it was built from give the same results for
## --sintax when both are masked the same way: makeudb_usearch runs DUST
## (its default --dbmask dust) and stores the masked sequences, and
## --sintax runs DUST on a fasta database under the same default (issue
## 570; before that fix, --sintax never ran DUST on a fasta database).
##
## LOWCOMP is a 69-nt low-complexity reference that DUST masks
## completely (longest unmasked stretch: 1 nt, hence no 8-mer at all).
## The query is LOWCOMP followed by the high-complexity SEQ, so the
## query itself always holds enough unique k-mers to be bootstrapped
## (>= 32 = subset_size); only the reference index changes.

## a fasta reference is DUST-masked by default, so the entry is not indexed
DESCRIPTION="--sintax DUST-masks a low-complexity fasta reference by default"
LOWCOMP="AATAATAACAATAATGAATAATTAATAATAACAATAATGAATAATTAATAATAACAATAATGAATAATT"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB_FASTA=$(mktemp)
printf ">low;tax=d:Bacteria,p:Lowcomplex\n%s\n" "${LOWCOMP}" > "${DB_FASTA}"
printf ">q\n%s%s\n" "${LOWCOMP}" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB_FASTA}" \
        --randseed 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    grep --quiet "p:Lowcomplex" && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB_FASTA}"
unset LOWCOMP SEQ DB_FASTA

## with --dbmask none, the fasta reference is not masked and the entry is indexed
DESCRIPTION="--sintax --dbmask none indexes a low-complexity fasta reference"
LOWCOMP="AATAATAACAATAATGAATAATTAATAATAACAATAATGAATAATTAATAATAACAATAATGAATAATT"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB_FASTA=$(mktemp)
printf ">low;tax=d:Bacteria,p:Lowcomplex\n%s\n" "${LOWCOMP}" > "${DB_FASTA}"
printf ">q\n%s%s\n" "${LOWCOMP}" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB_FASTA}" \
        --dbmask none \
        --randseed 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    grep --quiet "p:Lowcomplex" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB_FASTA}"
unset LOWCOMP SEQ DB_FASTA

## the same reference in a default UDB is DUST-masked out of the index
DESCRIPTION="--sintax loses a low-complexity reference DUST-masked by makeudb"
LOWCOMP="AATAATAACAATAATGAATAATTAATAATAACAATAATGAATAATTAATAATAACAATAATGAATAATT"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB_FASTA=$(mktemp)
DB_UDB=$(mktemp)
printf ">low;tax=d:Bacteria,p:Lowcomplex\n%s\n" "${LOWCOMP}" > "${DB_FASTA}"
"${VSEARCH}" \
    --makeudb_usearch "${DB_FASTA}" \
    --output "${DB_UDB}" \
    --quiet 2>/dev/null
printf ">q\n%s%s\n" "${LOWCOMP}" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB_UDB}" \
        --randseed 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    grep --quiet "p:Lowcomplex" && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB_FASTA}" "${DB_UDB}"
unset LOWCOMP SEQ DB_FASTA DB_UDB

## hence the two database formats classify the same query identically
DESCRIPTION="--sintax fasta and default UDB results are identical (dbmask)"
LOWCOMP="AATAATAACAATAATGAATAATTAATAATAACAATAATGAATAATTAATAATAACAATAATGAATAATT"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB_FASTA=$(mktemp)
DB_UDB=$(mktemp)
QUERY=$(mktemp)
printf ">low;tax=d:Bacteria,p:Lowcomplex\n%s\n" "${LOWCOMP}" > "${DB_FASTA}"
printf ">q\n%s%s\n" "${LOWCOMP}" "${SEQ}" > "${QUERY}"
"${VSEARCH}" \
    --makeudb_usearch "${DB_FASTA}" \
    --output "${DB_UDB}" \
    --quiet 2>/dev/null
FROM_FASTA=$("${VSEARCH}" --sintax "${QUERY}" --db "${DB_FASTA}" \
                 --randseed 1 --tabbedout /dev/stdout --quiet 2>/dev/null)
FROM_UDB=$("${VSEARCH}" --sintax "${QUERY}" --db "${DB_UDB}" \
               --randseed 1 --tabbedout /dev/stdout --quiet 2>/dev/null)
[[ "${FROM_FASTA}" == "${FROM_UDB}" ]] && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB_FASTA}" "${DB_UDB}" "${QUERY}"
unset LOWCOMP SEQ DB_FASTA DB_UDB QUERY FROM_FASTA FROM_UDB

## a UDB built with --dbmask none matches a fasta database used with --dbmask none
DESCRIPTION="--sintax UDB built with --dbmask none matches the fasta database with --dbmask none"
LOWCOMP="AATAATAACAATAATGAATAATTAATAATAACAATAATGAATAATTAATAATAACAATAATGAATAATT"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB_FASTA=$(mktemp)
DB_UDB=$(mktemp)
QUERY=$(mktemp)
printf ">low;tax=d:Bacteria,p:Lowcomplex\n%s\n" "${LOWCOMP}" > "${DB_FASTA}"
printf ">q\n%s%s\n" "${LOWCOMP}" "${SEQ}" > "${QUERY}"
"${VSEARCH}" \
    --makeudb_usearch "${DB_FASTA}" \
    --dbmask none \
    --output "${DB_UDB}" \
    --quiet 2>/dev/null
FROM_FASTA=$("${VSEARCH}" --sintax "${QUERY}" --db "${DB_FASTA}" --dbmask none \
                 --randseed 1 --tabbedout /dev/stdout --quiet 2>/dev/null)
FROM_UDB=$("${VSEARCH}" --sintax "${QUERY}" --db "${DB_UDB}" \
               --randseed 1 --tabbedout /dev/stdout --quiet 2>/dev/null)
[[ "${FROM_FASTA}" == "${FROM_UDB}" ]] && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB_FASTA}" "${DB_UDB}" "${QUERY}"
unset LOWCOMP SEQ DB_FASTA DB_UDB QUERY FROM_FASTA FROM_UDB

## --dbmask is inert on a UDB database: the sequences were masked (or
## not) when the UDB was built, and udb_read never consults the option
DESCRIPTION="--sintax --dbmask does not affect a UDB database"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB_FASTA=$(mktemp)
DB_UDB=$(mktemp)
QUERY=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB_FASTA}"
printf ">q\n%s\n" "${SEQ}" > "${QUERY}"
"${VSEARCH}" \
    --makeudb_usearch "${DB_FASTA}" \
    --output "${DB_UDB}" \
    --quiet 2>/dev/null
WITH_DUST=$("${VSEARCH}" --sintax "${QUERY}" --db "${DB_UDB}" --dbmask dust \
                --randseed 1 --tabbedout /dev/stdout --quiet 2>/dev/null)
WITH_NONE=$("${VSEARCH}" --sintax "${QUERY}" --db "${DB_UDB}" --dbmask none \
                --randseed 1 --tabbedout /dev/stdout --quiet 2>/dev/null)
[[ "${WITH_DUST}" == "${WITH_NONE}" ]] && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB_FASTA}" "${DB_UDB}" "${QUERY}"
unset SEQ DB_FASTA DB_UDB QUERY WITH_DUST WITH_NONE

## --tabbedout is accepted
DESCRIPTION="--tabbedout is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --tabbedout fails if output file cannot be written
DESCRIPTION="--tabbedout errors if output file cannot be written"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
OUTPUT_DIR=$(mktemp -d)
chmod u-w "${OUTPUT_DIR}"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --tabbedout "${OUTPUT_DIR}/output.tsv" \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
chmod u+w "${OUTPUT_DIR}" && rm -rf "${OUTPUT_DIR}"
unset SEQ OUTPUT_DIR


#*****************************************************************************#
#                                                                             #
#                            default behaviour                                #
#                                                                             #
#*****************************************************************************#

## output has 3 tab-separated columns without --sintax_cutoff
DESCRIPTION="--sintax output has 3 tab-separated columns (no --sintax_cutoff)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit (NF != 3)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## column 1 is the query label
DESCRIPTION="--sintax output column 1 is the query label"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">query1\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($1 != "query1")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## column 2 contains taxonomy with bootstrap confidence values
DESCRIPTION="--sintax output column 2 contains taxonomy with confidence values"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 !~ /^[a-z]:[^(]+\([0-9.]+\)/)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## column 3 is '+' for a plus-strand match (default)
DESCRIPTION="--sintax output column 3 is '+' (plus strand, default)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($3 != "+")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## one output line per query
DESCRIPTION="--sintax writes one output line per query"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk 'END {exit (NR != 1)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## two queries → two output lines
DESCRIPTION="--sintax writes one output line per query (two queries)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q1\n%s\n>q2\n%s\n" "${SEQ}" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk 'END {exit (NR != 2)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## a query with fewer than 32 unique k-mers is unclassified (empty taxonomy column)
## (37-nt sequence -> 30 possible 8-mers < 32 = subset_size, so no bootstrap runs)
DESCRIPTION="--sintax short query with < 32 unique k-mers is unclassified"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
SHORT="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAG"
printf ">q\n%s\n" "${SHORT}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 != "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ SHORT

## classified/total count is reported to stderr
DESCRIPTION="--sintax reports classified count to stderr"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/null 2>&1 | \
    grep -qi "classified" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## empty query file produces no output lines
DESCRIPTION="--sintax empty query produces no output"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf "" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk 'END {exit (NR != 0)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## empty query file: classified count reports "0 of 0"
DESCRIPTION="--sintax empty query reports 0 of 0 classified"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf "" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/null 2>&1 | \
    grep -q "0 of 0" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## fastq query input is classified correctly
DESCRIPTION="--sintax classifies fastq query correctly"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
QUAL=$(printf 'I%.0s' $(seq 1 50))
printf "@q\n%s\n+\n%s\n" "${SEQ}" "${QUAL}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 == "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ QUAL

## the query file is parsed inside the worker threads; since vsearch commit
## 5355315c an illegal query character is recorded and reported once from the
## main thread after the pool joins, instead of calling std::exit() from a
## worker while siblings are still writing (a data race). A malformed query
## must therefore fail with the same message at --threads > 1 as it does
## single-threaded ('-' is a fatal character in a query sequence).
DESCRIPTION="--sintax reports an illegal query character at --threads 4"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\nAC-GT%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --threads 4 \
        --tabbedout /dev/null 2>&1 >/dev/null | \
    grep -q "Illegal sequence character '-'" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## all 9 taxonomy levels are reported
DESCRIPTION="--sintax reports all 9 taxonomy levels"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:D,k:K,p:P,c:C,o:O,f:F,g:G,s:S,t:T\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 !~ /d:D.*k:K.*p:P.*c:C.*o:O.*f:F.*g:G.*s:S.*t:T/)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## DB header without ;tax= field: query gets empty taxonomy
DESCRIPTION="--sintax DB without ;tax= produces empty taxonomy"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s_no_taxonomy\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 != "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --sintax classifies correctly when a shared k-mer's DB count falls below the
## bitmap threshold (seqcount / 8), forcing the matchlist fallback in the k-mer
## index lookup. With 16 DB sequences, the threshold is 2; the query's 8-mers
## appear in exactly 1 DB sequence (kmercount == 1 < 2) so no bitmap is built for
## them and the k-mer counter loop walks the matchlist instead. The 15 filler
## sequences (AC-repeats) share no 8-mers with the query.
DESCRIPTION="--sintax uses matchlist fallback when shared k-mers are below bitmap threshold"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
FILLER="ACACACACACACACACACACACACACACACAC"
DB=$(mktemp)
printf ">s1;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
for n in 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16; do
    printf ">s%d;tax=d:Filler\n%s\n" "${n}" "${FILLER}" >> "${DB}"
done
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --dbmask none \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 !~ /d:Bacteria/)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ FILLER DB


#*****************************************************************************#
#                                                                             #
#                              core options                                   #
#                                                                             #
#*****************************************************************************#

## --sintax_cutoff is accepted
DESCRIPTION="--sintax_cutoff is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --sintax_cutoff 0.8 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --sintax_cutoff adds a 4th column to the output
DESCRIPTION="--sintax_cutoff adds a 4th column (filtered taxonomy)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --sintax_cutoff 0.8 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit (NF != 4)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --sintax_cutoff 0.0 is treated as no cutoff (column 4 absent; opt_sintax_cutoff > 0.0)
DESCRIPTION="--sintax_cutoff 0.0 produces 3 columns (treated as no cutoff)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --sintax_cutoff 0.0 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit (NF != 3)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --sintax_cutoff 0.01 includes all ranks in column 4 (all pass threshold 0.01)
DESCRIPTION="--sintax_cutoff 0.01 includes all classified ranks in column 4"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --sintax_cutoff 0.01 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($4 == "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --sintax_cutoff 1.0 with 100% confidence includes ranks in column 4
DESCRIPTION="--sintax_cutoff 1.0 includes ranks with 100% bootstrap support in column 4"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --sintax_cutoff 1.0 \
        --randseed 1 \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($4 == "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## column 4 (filtered taxonomy) contains no confidence values (no parentheses)
DESCRIPTION="--sintax column 4 (filtered taxonomy) has no confidence values"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --sintax_cutoff 0.01 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($4 ~ /\(/)}'  && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## unclassified query + --sintax_cutoff: output has 4 fields (all empty after label)
DESCRIPTION="--sintax_cutoff unclassified query produces 4-column output"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
SHORT="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAG"
printf ">q\n%s\n" "${SHORT}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --sintax_cutoff 0.8 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit (NF != 4)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ SHORT

## --sintax_cutoff with a negative value is rejected
DESCRIPTION="--sintax_cutoff rejects negative value"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_cutoff -0.1 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ

## --sintax_cutoff 0.99 filters ranks with less than 99% bootstrap support
## with multiple DB entries and different taxonomies, some ranks may have
## less than full support and be excluded from column 4
DESCRIPTION="--sintax_cutoff 0.99 can exclude low-confidence ranks from column 4"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s1;tax=d:Bacteria,p:Proteo,c:Gamma\n%s\n" "${SEQ}" > "${DB}"
printf ">s2;tax=d:Bacteria,p:Proteo,c:Alpha\n%s\n" "${SEQ}" >> "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_cutoff 0.99 \
        --sintax_random \
        --randseed 1 \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit (NF != 4)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## --sintax_random is accepted
DESCRIPTION="--sintax_random is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --sintax_random \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --sintax_random breaks ties between DB sequences with equal k-mer counts
DESCRIPTION="--sintax_random exercises random tie-breaking with equal k-mer DB seqs"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s1;tax=d:Archaea\n%s\n>s2;tax=d:Bacteria\n%s\n" "${SEQ}" "${SEQ}") \
        --sintax_random \
        --randseed 1 \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 == "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --sintax_random resolves ties by a seed-dependent random draw, so two
## different seeds break the same multi-way tie differently. Five identical
## DB sequences with distinct taxa form a clean tie that the draw resolves,
## making the classification (and its bootstrap support) depend on the seed.
## This guards against the seed being ignored, which would let every
## reproducibility test below pass vacuously.
DESCRIPTION="--sintax_random tie-breaking depends on the --randseed value"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s1;tax=d:A\n%s\n>s2;tax=d:B\n%s\n>s3;tax=d:C\n%s\n>s4;tax=d:D\n%s\n>s5;tax=d:E\n%s\n" \
    "${SEQ}" "${SEQ}" "${SEQ}" "${SEQ}" "${SEQ}" > "${DB}"
OUT1=$(printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 1 \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null)
OUT2=$(printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 2 \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null)
[ "${OUT1}" != "${OUT2}" ] && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB OUT1 OUT2

## with a fixed seed the classification is reproducible whatever the
## thread count: each query's random generator is seeded from its own
## substream, independent of which thread processes it (release-safe;
## the manpage documents the guarantee)
DESCRIPTION="--sintax --randseed gives identical results whatever the thread count"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s1;tax=d:A\n%s\n>s2;tax=d:B\n%s\n>s3;tax=d:C\n%s\n" \
    "${SEQ}" "${SEQ}" "${SEQ}" > "${DB}"
OUT1=$(printf ">q1\n%s\n>q2\n%s\n>q3\n%s\n" "${SEQ}" "${SEQ}" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 42 \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | sort)
OUT2=$(printf ">q1\n%s\n>q2\n%s\n>q3\n%s\n" "${SEQ}" "${SEQ}" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 42 \
        --threads 4 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | sort)
[ -n "${OUT1}" ] && [ "${OUT1}" = "${OUT2}" ] && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB OUT1 OUT2

## the stale warning 'randseed ... may not work as intended with
## multiple threads' was removed after the 2026-08-15 documentation
## audit (the reproducibility guarantee above holds); this test fails
## against vsearch 2.31.0 and older, which still print it
DESCRIPTION="--sintax --randseed with multiple threads does not warn"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s1;tax=d:A\n%s\n" "${SEQ}") \
        --randseed 42 \
        --threads 2 \
        --tabbedout /dev/null 2>&1 | \
    grep -qi "may not work as intended" && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
unset SEQ

## taxon names end at the ';' closing the tax= field: a comma in a
## later header field must not extend the last taxon name across the
## ';'. vsearch 2.31.0 and older scanned to the end of the header
## (yielding 'p:BBB;foo=1' here), so this test fails against released
## binaries
DESCRIPTION="--sintax stops taxon names at the end of the tax= field"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">r1;tax=d:AAA,p:BBB;foo=1,2\n%s\n" "${SEQ}") \
        --randseed 42 \
        --quiet \
        --tabbedout - | \
    cut -f 2 | \
    grep -qx "d:AAA(1.00),p:BBB(1.00)" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## a fixed --randseed makes --sintax_random reproducible from run to run,
## even when the random draw materially drives the result. Unlike the single
## unambiguous reference used in other reproducibility tests, this five-way
## tie forces the draw to choose the winner, so identical output on a repeat
## run is a non-trivial check that the seeded stream is stable.
DESCRIPTION="--sintax_random + fixed --randseed is reproducible (multi-way tie)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
TABBEDOUT1=$(mktemp)
TABBEDOUT2=$(mktemp)
printf ">s1;tax=d:A\n%s\n>s2;tax=d:B\n%s\n>s3;tax=d:C\n%s\n>s4;tax=d:D\n%s\n>s5;tax=d:E\n%s\n" \
    "${SEQ}" "${SEQ}" "${SEQ}" "${SEQ}" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 42 \
        --threads 1 \
        --tabbedout "${TABBEDOUT1}" \
        --quiet 2>/dev/null
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 42 \
        --threads 1 \
        --tabbedout "${TABBEDOUT2}" \
        --quiet 2>/dev/null
diff -q "${TABBEDOUT1}" "${TABBEDOUT2}" > /dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}" "${TABBEDOUT1}" "${TABBEDOUT2}"
unset SEQ DB TABBEDOUT1 TABBEDOUT2

## confidence values (rcedgar/usearch12#25): ranks are decided from the
## highest down, and each confidence is a share of all counted bootstrap
## replicates, as in the SINTAX paper, not a product of the values of the
## higher ranks (usearch 12 multiplies them). Six identical DB sequences,
## five with one lineage and one with a lineage that differs at every rank:
## the confidence is the same at every rank (about 5/6), with no decay.
DESCRIPTION="--sintax confidence does not decay from rank to rank (usearch12 #25)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
for i in 1 2 3 4 5 ; do
    printf ">a%d;tax=d:dA,p:pA,c:cA,o:oA,f:fA,g:gA\n%s\n" "${i}" "${SEQ}"
done > "${DB}"
printf ">b;tax=d:dB,p:pB,c:cB,o:oB,f:fB,g:gB\n%s\n" "${SEQ}" >> "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 1 \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' '{
        n = split($2, ranks, ",")
        if (n != 6) { exit 1 }
        for (i = 1; i <= n; i++) {
            match(ranks[i], /\([0-9.]+\)/)
            value[i] = substr(ranks[i], RSTART + 1, RLENGTH - 2) + 0
        }
        for (i = 2; i <= n; i++) { if (value[i] != value[1]) { exit 1 } }
        exit (value[1] <= 0 || value[1] >= 1)
    }' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## nested split: p is P1 for 8 DB sequences out of 10, and c splits P1
## into C1 and C2 (4 each); o follows c. The confidence at c is a share of
## all counted replicates (below 0.5), not a share among the P1 winners
## (which would be 0.5 or more); it is lower than at p, and o, which does
## not split c, keeps the confidence of c.
DESCRIPTION="--sintax confidence is a share of all counted replicates (nested split)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
for i in 1 2 3 4 ; do
    printf ">x%d;tax=d:D,p:P1,c:C1,o:O1\n%s\n" "${i}" "${SEQ}"
    printf ">y%d;tax=d:D,p:P1,c:C2,o:O2\n%s\n" "${i}" "${SEQ}"
done > "${DB}"
for i in 1 2 ; do
    printf ">z%d;tax=d:D,p:P2,c:C3,o:O3\n%s\n" "${i}" "${SEQ}"
done >> "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 1 \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' '{
        n = split($2, ranks, ",")
        if (n != 4) { exit 1 }
        for (i = 1; i <= n; i++) {
            match(ranks[i], /\([0-9.]+\)/)
            value[i] = substr(ranks[i], RSTART + 1, RLENGTH - 2) + 0
        }
        # d, p, c, o
        exit !(value[1] == 1 && value[3] < value[2] && value[3] < 0.5 && value[4] == value[3])
    }' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## default tie-breaking prefers the earlier DB sequence when same length
DESCRIPTION="--sintax default tie-breaking prefers earlier DB sequence (same length)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">first;tax=d:Archaea\n%s\n>second;tax=d:Bacteria\n%s\n" "${SEQ}" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 !~ /d:Archaea/)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## default tie-breaking picks the shortest DB sequence (short first)
## LONG embeds SHORT between non-matching padding, so the query SHORT
## hits both DB entries with the same k-mer count; the shorter one wins.
DESCRIPTION="--sintax default tie-breaking picks the shortest DB sequence (short first)"
SHORT="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
PAD="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
LONG="${PAD}${SHORT}${PAD}${PAD}${PAD}"
printf ">q\n%s\n" "${SHORT}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s1;tax=d:short\n%s\n>s2;tax=d:long\n%s\n" "${SHORT}" "${LONG}") \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 !~ /d:short/)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SHORT PAD LONG

## default tie-breaking picks the shortest DB sequence (long first)
## regression guard for vsearch commit adc51cb: ties were resolved by
## input order, not length. Swapping DB entries must not flip the pick.
DESCRIPTION="--sintax default tie-breaking picks the shortest DB sequence (long first)"
SHORT="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
PAD="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
LONG="${PAD}${SHORT}${PAD}${PAD}${PAD}"
printf ">q\n%s\n" "${SHORT}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s1;tax=d:long\n%s\n>s2;tax=d:short\n%s\n" "${LONG}" "${SHORT}") \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 !~ /d:short/)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SHORT PAD LONG

## same-length tie-breaking is input-order driven, not taxonomic:
## symmetric to the Archaea-first test above, swapping the DB order
## must swap the prediction
DESCRIPTION="--sintax default tie-breaking prefers earlier DB sequence (Bacteria first)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">first;tax=d:Bacteria\n%s\n>second;tax=d:Archaea\n%s\n" "${SEQ}" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 !~ /d:Bacteria/)}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## --strand plus is accepted
DESCRIPTION="--strand plus is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --strand plus \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --strand both is accepted
DESCRIPTION="--strand both is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --strand both \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --strand both: plus strand match is reported as '+'
DESCRIPTION="--strand both reports '+' for plus-strand match"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --strand both \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($3 != "+")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --strand both: minus strand match is reported as '-'
## RCSEQ is the reverse complement of SEQ; it matches the DB only on the minus strand
DESCRIPTION="--strand both reports '-' for minus-strand match"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
RCSEQ="GTAATTCCGATTAACGCTTGCACCCTCCGTATTACCGCGGCTGCTGGCAC"
printf ">q\n%s\n" "${RCSEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --strand both \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($3 != "-")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ RCSEQ

## --strand both with palindromic query: equal score on both strands defaults to '+'
## PALSEQ is an 80-nt palindrome (equal to its own reverse complement, 71 unique 8-mers)
DESCRIPTION="--strand both with palindromic query defaults to plus strand"
PALSEQ="ATGCTAGCAACTTGGCCAATCGGTAACCTTGGAATCGCTATAGCGATTCCAAGGTTACCGATTGGCCAAGTTGCTAGCAT"
printf ">q\n%s\n" "${PALSEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${PALSEQ}") \
        --strand both \
        --randseed 1 \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($3 != "+")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset PALSEQ

## --strand both: when best k-mer counts tie between strands, the strand with more
## successful bootstraps wins (plus on >= ties); the ref has only 3 unique 8-mers so
## the maximum per-bootstrap k-mer count caps at 3 on both strands, guaranteeing a
## best-count tie — the specific --randseed selects a plus-strand boot_count win.
## PALQ is a 40-nt palindrome (33 unique 8-mers); PALREF is a 10-nt palindrome sharing
## exactly 3 unique 8-mers with PALQ.
DESCRIPTION="--strand both breaks best-count tie by bootstrap count (plus wins)"
PALQ="ACTTAGGCAATCAAGGCATGCATGCCTTGATTGCCTAAGT"
PALREF="GCATGCATGC"
printf ">q\n%s\n" "${PALQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${PALREF}") \
        --strand both \
        --randseed 1 \
        --threads 1 \
        --minseqlength 10 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($3 != "+")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset PALQ PALREF

## --strand both: when best k-mer counts tie between strands and the minus strand has
## strictly more successful bootstraps, the minus strand wins the tie-break. Same
## capped setup as above (max best-count = 3 on both strands); --randseed 6 selects a
## minus-strand boot_count win.
DESCRIPTION="--strand both breaks best-count tie by bootstrap count (minus wins)"
PALQ="ACTTAGGCAATCAAGGCATGCATGCCTTGATTGCCTAAGT"
PALREF="GCATGCATGC"
printf ">q\n%s\n" "${PALQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${PALREF}") \
        --strand both \
        --randseed 5 \
        --threads 1 \
        --minseqlength 10 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($3 != "-")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset PALQ PALREF

## --strand minus is rejected (only plus and both are valid)
DESCRIPTION="--strand minus is rejected"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --strand minus \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ

## --randseed is accepted
DESCRIPTION="--randseed is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --randseed 42 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --randseed 0 is accepted (use pseudo-random seed)
DESCRIPTION="--randseed 0 is accepted (pseudo-random seed)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --randseed 0 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --randseed combined with --threads 1 gives reproducible results
DESCRIPTION="--randseed + --threads 1 gives reproducible results"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
TABBEDOUT1=$(mktemp)
TABBEDOUT2=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria,c:Gamma,o:Entero,f:Fam,g:Gen,s:Spe\n%s\n" \
    "${SEQ}" > "${DB}"
printf ">q1\n%s\n>q2\n%s\n" "${SEQ}" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --randseed 42 \
        --threads 1 \
        --tabbedout "${TABBEDOUT1}" \
        --quiet 2>/dev/null
printf ">q1\n%s\n>q2\n%s\n" "${SEQ}" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --randseed 42 \
        --threads 1 \
        --tabbedout "${TABBEDOUT2}" \
        --quiet 2>/dev/null
diff -q "${TABBEDOUT1}" "${TABBEDOUT2}" > /dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}" "${TABBEDOUT1}" "${TABBEDOUT2}"
unset SEQ DB TABBEDOUT1 TABBEDOUT2

## since vsearch commit ad0b38a3, a fixed --randseed makes the
## classification reproducible regardless of the number of threads (the
## per-query random draws no longer depend on thread scheduling). Output
## line order can still vary with --threads, so the results are sorted
## before being compared. The palindromic setup forces a plus/minus
## strand tie broken by a seed-dependent random draw, and the eight
## queries are enough to be split across the four threads.
DESCRIPTION="--randseed gives identical classification regardless of --threads"
PALQ="ACTTAGGCAATCAAGGCATGCATGCCTTGATTGCCTAAGT"
PALREF="GCATGCATGC"
DB=$(mktemp)
TABBEDOUT1=$(mktemp)
TABBEDOUT4=$(mktemp)
QUERIES=$(printf ">q%d\n${PALQ}\n" 1 2 3 4 5 6 7 8)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${PALREF}" > "${DB}"
printf "%s\n" "${QUERIES}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --strand both \
        --randseed 1 \
        --threads 1 \
        --minseqlength 10 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    sort > "${TABBEDOUT1}"
printf "%s\n" "${QUERIES}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --strand both \
        --randseed 1 \
        --threads 4 \
        --minseqlength 10 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    sort > "${TABBEDOUT4}"
diff -q "${TABBEDOUT1}" "${TABBEDOUT4}" > /dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}" "${TABBEDOUT1}" "${TABBEDOUT4}"
unset PALQ PALREF DB TABBEDOUT1 TABBEDOUT4 QUERIES

## the reproducible RNG (vsearch commit bdedadfd) seeds the random draw per
## query rather than per thread, so --sintax_random classifications no longer
## depend on the thread count. The five-way tie is resolved by the draw and
## the eight queries are spread across the four threads; sorting removes the
## processing-order differences the manual warns about, leaving only the
## classifications to compare.
DESCRIPTION="--sintax_random classification is identical for --threads 1 and 4"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
TABBEDOUT1=$(mktemp)
TABBEDOUT4=$(mktemp)
QUERIES=$(printf ">q%d\n${SEQ}\n" 1 2 3 4 5 6 7 8)
printf ">s1;tax=d:A\n%s\n>s2;tax=d:B\n%s\n>s3;tax=d:C\n%s\n>s4;tax=d:D\n%s\n>s5;tax=d:E\n%s\n" \
    "${SEQ}" "${SEQ}" "${SEQ}" "${SEQ}" "${SEQ}" > "${DB}"
printf "%s\n" "${QUERIES}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 7 \
        --threads 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    sort > "${TABBEDOUT1}"
printf "%s\n" "${QUERIES}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 7 \
        --threads 4 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    sort > "${TABBEDOUT4}"
diff -q "${TABBEDOUT1}" "${TABBEDOUT4}" > /dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}" "${TABBEDOUT1}" "${TABBEDOUT4}"
unset SEQ DB TABBEDOUT1 TABBEDOUT4 QUERIES

## before vsearch commit bdedadfd a multi-threaded run drew from a shared
## generator, so with --threads > 1 the result varied from run to run even
## with a fixed seed. Two --threads 4 runs of the seed-driven five-way tie
## must now produce identical (sorted) classifications.
DESCRIPTION="--sintax_random + --randseed is reproducible run to run at --threads 4"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
TABBEDOUT1=$(mktemp)
TABBEDOUT2=$(mktemp)
QUERIES=$(printf ">q%d\n${SEQ}\n" 1 2 3 4 5 6 7 8)
printf ">s1;tax=d:A\n%s\n>s2;tax=d:B\n%s\n>s3;tax=d:C\n%s\n>s4;tax=d:D\n%s\n>s5;tax=d:E\n%s\n" \
    "${SEQ}" "${SEQ}" "${SEQ}" "${SEQ}" "${SEQ}" > "${DB}"
printf "%s\n" "${QUERIES}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 7 \
        --threads 4 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    sort > "${TABBEDOUT1}"
printf "%s\n" "${QUERIES}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --sintax_random \
        --randseed 7 \
        --threads 4 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    sort > "${TABBEDOUT2}"
diff -q "${TABBEDOUT1}" "${TABBEDOUT2}" > /dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}" "${TABBEDOUT1}" "${TABBEDOUT2}"
unset SEQ DB TABBEDOUT1 TABBEDOUT2 QUERIES

## --threads is accepted
DESCRIPTION="--threads is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --threads 2 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --threads 1 is accepted
DESCRIPTION="--threads 1 is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --threads 1 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --dbmask none is accepted
DESCRIPTION="--dbmask none is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --dbmask none \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --dbmask dust is accepted
DESCRIPTION="--dbmask dust is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --dbmask dust \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --dbmask soft is accepted
DESCRIPTION="--dbmask soft is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --dbmask soft \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## issue 570: an all-lowercase reference database is unusable with
## --dbmask soft, which masks every reference k-mer. The reference then
## holds no k-mer at all and every query comes back unclassified.
## vsearch warns.
DESCRIPTION="issue 570: --sintax --dbmask soft warns about an all-lowercase reference database"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" | tr "ACGT" "acgt") \
        --dbmask soft \
        --tabbedout /dev/null \
        --quiet 2>&1 | \
    grep --quiet "1 of 1 sequences yielded no k-mer for the index" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## same reference, --dbmask none: lowercase is indexed, no warning
DESCRIPTION="--sintax --dbmask none does not warn about a lowercase reference"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" | tr "ACGT" "acgt") \
        --dbmask none \
        --tabbedout /dev/null \
        --quiet 2>&1 | \
    grep --quiet "yielded no k-mer for the index" && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
unset SEQ

## issue 570: same reference, default --dbmask dust: DUST ignores the
## case of the input, so the lowercase reference is indexed and the
## query is classified
DESCRIPTION="issue 570: --sintax classifies against an all-lowercase reference by default"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" | tr "ACGT" "acgt") \
        --randseed 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    grep --quiet "p:Proteobacteria" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## an ordinary reference database must not trigger the warning
DESCRIPTION="--sintax does not warn about an indexable reference database"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/null \
        --quiet 2>&1 | \
    grep --quiet "yielded no k-mer for the index" && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
unset SEQ

## --wordlength is accepted (uses default value of 8)
DESCRIPTION="--wordlength is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --wordlength 8 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --wordlength 3 is accepted (minimum value)
DESCRIPTION="--wordlength 3 is accepted (minimum)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --wordlength 3 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## test requires too much RAM
# ## --wordlength 15 is accepted (maximum value)
# DESCRIPTION="--wordlength 15 is accepted (maximum)"
# SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
# printf ">q\n%s\n" "${SEQ}" | \
#     "${VSEARCH}" \
#         --sintax - \
#         --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
#         --wordlength 15 \
#         --tabbedout /dev/null \
#         --quiet 2>/dev/null && \
#     success "${DESCRIPTION}" || \
#         failure "${DESCRIPTION}"
# unset SEQ

## --wordlength 2 is rejected (below the minimum of 3)
DESCRIPTION="--wordlength 2 is rejected (below minimum of 3)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --wordlength 2 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ

## --wordlength 16 is rejected (above the maximum of 15)
DESCRIPTION="--wordlength 16 is rejected (above maximum of 15)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --wordlength 16 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ


#*****************************************************************************#
#                                                                             #
#                            secondary options                                #
#                                                                             #
#*****************************************************************************#

## --bzip2_decompress: bzip2-compressed query file is auto-detected and classified
DESCRIPTION="--sintax accepts bzip2-compressed query file (auto-detection)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
QUERY=$(mktemp)
printf ">q\n%s\n" "${SEQ}" | bzip2 > "${QUERY}.bz2"
"${VSEARCH}" \
    --sintax "${QUERY}.bz2" \
    --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
    --tabbedout /dev/null \
    --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${QUERY}" "${QUERY}.bz2"
unset SEQ QUERY

## --gzip_decompress is accepted (with actual gzip-compressed input pipe)
DESCRIPTION="--gzip_decompress is accepted (gzip-compressed stdin)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | gzip | \
    "${VSEARCH}" \
        --sintax - \
        --gzip_decompress \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --gzip_decompress reads gzip-compressed input and classifies correctly
DESCRIPTION="--gzip_decompress classifies gzip-compressed query correctly"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | gzip | \
    "${VSEARCH}" \
        --sintax - \
        --gzip_decompress \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 == "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## Decompression-flag × input-stream matrix for stdin pipes. Together with
## the two tests above (gzip stdin + --gzip_decompress), the six tests below
## cover all 3 (plain/gzip/bzip2) × 2 (--gzip_decompress/--bzip2_decompress)
## combinations. Regression guard for vsearch commit 92ce5ba (bzip2 stdin
## with --db present used to fail). --db is a real file in all tests: the
## fix relies on seekable-file auto-detection, which does not apply to
## process substitution (bash <(...) is a pipe).

## zlib passes non-gzip bytes through, so a plain stdin pipe with
## --gzip_decompress is accepted (implementation quirk, not a bug)
DESCRIPTION="--gzip_decompress accepts plain stdin pipe"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --gzip_decompress \
        --db "${DB}" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## bzip2 decoder is strict: a plain stdin pipe with --bzip2_decompress fails
DESCRIPTION="--bzip2_decompress rejects plain stdin pipe"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --bzip2_decompress \
        --db "${DB}" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## gzip-compressed stdin pipe with --bzip2_decompress fails
DESCRIPTION="--bzip2_decompress rejects gzip-compressed stdin pipe"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | gzip | \
    "${VSEARCH}" \
        --sintax - \
        --bzip2_decompress \
        --db "${DB}" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## bzip2-compressed stdin pipe with --gzip_decompress fails
DESCRIPTION="--gzip_decompress rejects bzip2-compressed stdin pipe"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | bzip2 | \
    "${VSEARCH}" \
        --sintax - \
        --gzip_decompress \
        --db "${DB}" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## bzip2-compressed stdin pipe with --bzip2_decompress is accepted
## (this combination was broken before vsearch commit 92ce5ba when --db
## was also present: --db got the bzip2 format instead of auto-detection)
DESCRIPTION="--bzip2_decompress accepts bzip2-compressed stdin pipe"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | bzip2 | \
    "${VSEARCH}" \
        --sintax - \
        --bzip2_decompress \
        --db "${DB}" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## bzip2-compressed stdin pipe is decoded and classified correctly
DESCRIPTION="--bzip2_decompress classifies bzip2-compressed stdin pipe"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | bzip2 | \
    "${VSEARCH}" \
        --sintax - \
        --bzip2_decompress \
        --db "${DB}" \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 == "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ DB

## --fastq_ascii is accepted (with fastq query)
DESCRIPTION="--fastq_ascii is accepted (with fastq query)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
QUAL="IIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIII"
printf "@q\n%s\n+\n%s\n" "${SEQ}" "${QUAL}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --fastq_ascii 33 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ QUAL

## --fastq_ascii 33 is accepted
DESCRIPTION="--fastq_ascii 33 is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
QUAL="IIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIII"
printf "@q\n%s\n+\n%s\n" "${SEQ}" "${QUAL}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --fastq_ascii 33 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ QUAL

## --fastq_ascii 64 is accepted
DESCRIPTION="--fastq_ascii 64 is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
## quality scores for offset 64 (ASCII 64 + 0 = '@' = minimum quality)
QUAL="@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@"
printf "@q\n%s\n+\n%s\n" "${SEQ}" "${QUAL}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --fastq_ascii 64 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ QUAL

## --fastq_ascii 50 is rejected (only 33 or 64 allowed)
DESCRIPTION="--fastq_ascii 50 is rejected"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
QUAL="IIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIII"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf "@q\n%s\n+\n%s\n" "${SEQ}" "${QUAL}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --fastq_ascii 50 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ QUAL

## --fastq_qmax is accepted (with fastq query)
DESCRIPTION="--fastq_qmax is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
QUAL="IIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIII"
printf "@q\n%s\n+\n%s\n" "${SEQ}" "${QUAL}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --fastq_qmax 41 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ QUAL

## --fastq_qmin is accepted (with fastq query)
DESCRIPTION="--fastq_qmin is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
QUAL="IIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIII"
printf "@q\n%s\n+\n%s\n" "${SEQ}" "${QUAL}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --fastq_qmin 0 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ QUAL

## --label_suffix is accepted (does not affect --tabbedout output)
DESCRIPTION="--label_suffix is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --label_suffix ";modified" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --label_suffix does not alter query label in tabbedout output
DESCRIPTION="--label_suffix does not alter query label in tabbedout"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">query1\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --label_suffix ";modified" \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($1 != "query1")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --log is accepted
DESCRIPTION="--log is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
LOG=$(mktemp)
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --log "${LOG}" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${LOG}"
unset SEQ LOG

## --log contains the classified/total count
DESCRIPTION="--log contains classified count"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
LOG=$(mktemp)
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --log "${LOG}" \
        --tabbedout /dev/null \
        --quiet 2>/dev/null
grep -qi "classified" "${LOG}" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
rm -f "${LOG}"
unset SEQ LOG

## --maxseqlength is accepted
DESCRIPTION="--maxseqlength is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --maxseqlength 50000 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --maxseqlength discards long DB sequences (query is unclassified when DB is empty)
DESCRIPTION="--maxseqlength discards DB sequences above the threshold"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
## maxseqlength=49 discards the 50-nt DB sequence, leaving an empty DB
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --maxseqlength 49 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 != "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --minseqlength is accepted
DESCRIPTION="--minseqlength is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --minseqlength 1 \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --minseqlength discards short DB sequences (query is unclassified when DB is empty)
DESCRIPTION="--minseqlength discards DB sequences below the threshold"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
## DB has a 20-nt sequence; default minseqlength=32 discards it
DB_SHORT="GTGCCAGCAGCCGCGGTAAT"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${DB_SHORT}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 != "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ DB_SHORT

## --minseqlength 1 allows short DB sequences that would otherwise be discarded
DESCRIPTION="--minseqlength 1 allows short DB sequences"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
## DB has a 20-nt sequence; with --minseqlength 1 it is kept and query is classified
DB_SHORT="GTGCCAGCAGCCGCGGTAAT"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${DB_SHORT}") \
        --minseqlength 1 \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($2 == "")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ DB_SHORT

## --no_progress is accepted
DESCRIPTION="--no_progress is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --no_progress \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --notrunclabels is on by default for --sintax (headers with spaces are preserved)
DESCRIPTION="--notrunclabels is on by default (header with space is preserved)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">query with spaces\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/stdout \
        --quiet 2>/dev/null | \
    awk -F'\t' 'NR == 1 {exit ($1 != "query with spaces")}' && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --notrunclabels is accepted explicitly
DESCRIPTION="--notrunclabels is accepted"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">query with spaces\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --notrunclabels \
        --tabbedout /dev/null \
        --quiet 2>/dev/null && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --quiet suppresses the classified count message on stderr
DESCRIPTION="--quiet suppresses the classified count on stderr"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/null \
        --quiet 2>&1 | \
    grep -qi "classified" && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
unset SEQ


#*****************************************************************************#
#                                                                             #
#                              invalid options                                #
#                                                                             #
#*****************************************************************************#

## there is no leave-one-out option for --sintax: --self is rejected
## (rcedgar/usearch12#28: usearch's -self with -sintax compares query and
## target indices, not labels)
DESCRIPTION="--self is not a valid option for --sintax (usearch12 #28)"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db <(printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}") \
        --tabbedout /dev/null \
        --self \
        --quiet 2>&1 | \
    grep -qx "Invalid option(s): --self" && \
    success "${DESCRIPTION}" || \
        failure "${DESCRIPTION}"
unset SEQ

## --uc is not a valid option for --sintax
DESCRIPTION="--uc is not a valid option for --sintax"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --tabbedout /dev/null \
        --uc /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ

## --matched is not a valid option for --sintax
DESCRIPTION="--matched is not a valid option for --sintax"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB}" \
        --tabbedout /dev/null \
        --matched /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB}"
unset SEQ

## --notmatched is not a valid option for --sintax
DESCRIPTION="--notmatched is not a valid option for --sintax"
SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAATCGGAATTAC"
DB2=$(mktemp)
printf ">s;tax=d:Bacteria,p:Proteobacteria\n%s\n" "${SEQ}" > "${DB2}"
printf ">q\n%s\n" "${SEQ}" | \
    "${VSEARCH}" \
        --sintax - \
        --db "${DB2}" \
        --tabbedout /dev/null \
        --notmatched /dev/null \
        --quiet 2>/dev/null && \
    failure "${DESCRIPTION}" || \
        success "${DESCRIPTION}"
rm -f "${DB2}"
unset SEQ


#*****************************************************************************#
#                                                                             #
#                               memory leaks                                  #
#                                                                             #
#*****************************************************************************#

## valgrind: search for errors and memory leaks
if [[ "${VALGRIND_WORKS}" == "true" ]] ; then

    SEQ="GTGCCAGCAGCCGCGGTAATACGGAGGGTGCAAGCGTTAA"  # 39 nt
    LOG=$(mktemp)
    QUERY=$(mktemp)
    DB=$(mktemp)
    printf ">q\n%s\n" "${SEQ}" > "${QUERY}"
    printf ">s;tax=d:d,p:p,c:c,o:o,f:f,g:g,s:s,t:t\n%s\n" "${SEQ}" > "${DB}"
    valgrind \
        --log-file="${LOG}" \
        --leak-check=full \
        "${VSEARCH}" \
        --sintax "${QUERY}" \
        --db "${DB}" \
        --minseqlength 1 \
        --tabbedout /dev/null \
        --strand both \
        --log /dev/null 2> /dev/null
    DESCRIPTION="--sintax valgrind (no leak memory)"
    grep -q "in use at exit: 0 bytes" "${LOG}" && \
        success "${DESCRIPTION}" || \
            failure "${DESCRIPTION}"
    DESCRIPTION="--sintax valgrind (no errors)"
    grep -q "ERROR SUMMARY: 0 errors" "${LOG}" && \
        success "${DESCRIPTION}" || \
            failure "${DESCRIPTION}"
    rm -f "${LOG}" "${QUERY}" "${DB}"
    unset SEQ LOG QUERY DB DESCRIPTION
fi


#*****************************************************************************#
#                                                                             #
#                                    notes                                    #
#                                                                             #
#*****************************************************************************#

## To Do List:
##
## - make a script to transform silva (use silva slv tax), Unite,
##   GreenGenes and the barcode of life into a format usable by sintax,
## - test if results are subject-order dependent (users should be able
##   to use a fix seed).

exit 0
