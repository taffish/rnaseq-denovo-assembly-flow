#!/bin/sh
set -eu

script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
project_dir=$(CDPATH= cd "$script_dir/.." && pwd)
bio_apps_dir=$(CDPATH= cd "$project_dir/../../../.." && pwd)
rna_seq_dir=$(CDPATH= cd "$project_dir/../.." && pwd)
default_testdata="$rna_seq_dir/test-data/yeast/data/03_results"
testdata_root=${TAFFISH_RNASEQ_TESTDATA:-$default_testdata}

for target_dir in \
    "$bio_apps_dir/tools/trinity/target" \
    "$bio_apps_dir/tools/spades/target" \
    "$bio_apps_dir/tools/fastqc/target" \
    "$bio_apps_dir/tools/fastp/target" \
    "$bio_apps_dir/tools/seqkit/target" \
    "$bio_apps_dir/tools/busco/target" \
    "$bio_apps_dir/tools/multiqc/target"
do
    if [ -d "$target_dir" ]; then
        PATH="$target_dir:$PATH"
    fi
done
export PATH

if ! command -v taf >/dev/null 2>&1; then
    echo "formal: taf command not found in PATH." >&2
    exit 127
fi

if ! command -v gzip >/dev/null 2>&1; then
    echo "formal: gzip command not found in PATH." >&2
    exit 127
fi

fastq_pkg="$testdata_root/yeast-snf2-fastq-mini-v1"
wt_read="$fastq_pkg/reads/WT_01.fq.gz"
ko_read="$fastq_pkg/reads/SNF2KO_01.fq.gz"

if [ ! -s "$wt_read" ] || [ ! -s "$ko_read" ]; then
    echo "formal: skipped: missing yeast FASTQ package under $fastq_pkg" >&2
    exit 0
fi

TAFFISH_CONTAINER_BACKEND=${TAFFISH_CONTAINER_BACKEND:-podman}
export TAFFISH_CONTAINER_BACKEND
TAF_HISTORY_MODE=${TAF_HISTORY_MODE:-off}
export TAF_HISTORY_MODE

tmpdir=$(mktemp -d "$project_dir/.taf-formal.XXXXXX")
cleanup() {
    cd "$project_dir" 2>/dev/null || :
    rm -rf "$tmpdir"
}
trap cleanup EXIT INT TERM HUP

subset_reads() {
    src=$1
    dest=$2
    reads=$3
    gzip -cd "$src" | awk -v max_lines="$((reads * 4))" 'NR <= max_lines { print }' | gzip -c > "$dest"
    test -s "$dest"
}

cd "$project_dir"

echo "[FORMAL] taf check"
taf check

echo "[FORMAL] taf build"
taf build

flow_cmd="$project_dir/target/taf-rnaseq-denovo-assembly-flow-v0.2.0-r1"
if [ ! -x "$flow_cmd" ]; then
    echo "formal: built flow command is missing or not executable: $flow_cmd" >&2
    exit 1
fi

run_dir="$tmpdir/run"
reads_dir="$run_dir/reads"
mkdir -p "$reads_dir"

echo "[FORMAL] prepare yeast FASTQ subset"
subset_reads "$wt_read" "$reads_dir/WT_01.subset.fq.gz" 2000
subset_reads "$ko_read" "$reads_dir/SNF2KO_01.subset.fq.gz" 2000
{
    printf 'sample_id\tread1\tcondition\n'
    printf 'WT_01\treads/WT_01.subset.fq.gz\tWT\n'
    printf 'SNF2KO_01\treads/SNF2KO_01.subset.fq.gz\tsnf2_KO\n'
} > "$run_dir/samples.tsv"

echo "[FORMAL] rnaseq-denovo-assembly-flow yeast FASTQ subset"
(
    cd "$run_dir"
    "$flow_cmd" \
        --samples samples.tsv \
        --outdir denovo-assembly-out \
        --threads 2 \
        --max-memory 2G \
        --min-contig-len 100 \
        --skip-fastqc \
        --no-normalize
)
cd "$project_dir"

out="$run_dir/denovo-assembly-out"

test -s "$out/03_results/transcripts/assembled_transcripts.fa"
test -s "$out/03_results/transcripts/assembled_transcripts.filtered.fa"
test -s "$out/03_results/assembly_qc/assembly_stats.tsv"
test -s "$out/03_results/assembly_qc/read_support.tsv"
test -s "$out/03_results/assembly_qc/busco_summary.tsv"
test -s "$out/04_reports/assembly_summary.tsv"
test -s "$out/04_reports/multiqc_report.html"
test -s "$out/04_reports/commands.sh"
test -s "$out/04_reports/versions.tsv"
test -s "$out/04_reports/methods.txt"
test -s "$out/04_reports/flow_summary.tsv"
test -s "$out/run.manifest.json"

grep -F 'sample_count	2' "$out/04_reports/flow_summary.tsv" >/dev/null
grep -F 'assembler	trinity' "$out/04_reports/flow_summary.tsv" >/dev/null
grep -F 'status	skipped' "$out/03_results/assembly_qc/busco_summary.tsv" >/dev/null
grep -F 'WT_01' "$out/03_results/assembly_qc/read_support.tsv" >/dev/null
grep -F 'SNF2KO_01' "$out/03_results/assembly_qc/read_support.tsv" >/dev/null

filtered_count=$(awk -F '\t' '$1 == "filtered" && $2 == "transcript_count" { print $3 }' "$out/03_results/assembly_qc/assembly_stats.tsv")
if [ "${filtered_count:-0}" -lt 1 ]; then
    echo "formal: expected at least one filtered transcript, got ${filtered_count:-0}" >&2
    exit 1
fi

if command -v python3 >/dev/null 2>&1; then
    python3 -m json.tool "$out/run.manifest.json" >/dev/null
fi

stray=$(find "$run_dir" -mindepth 1 -maxdepth 1 ! -name reads ! -name samples.tsv ! -name denovo-assembly-out -print)
if [ -n "$stray" ]; then
    echo "formal: flow wrote unexpected files outside outdir:" >&2
    printf '%s\n' "$stray" >&2
    exit 1
fi

echo "[FORMAL] ok"
