#!/bin/sh
set -eu

script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
project_dir=$(CDPATH= cd "$script_dir/.." && pwd)
bio_apps_dir=$(CDPATH= cd "$project_dir/../../../.." && pwd)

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
    echo "smoke: taf command not found in PATH." >&2
    exit 127
fi

if ! command -v taffish >/dev/null 2>&1; then
    echo "smoke: taffish command not found in PATH." >&2
    exit 127
fi

for dep in \
    taf-trinity-v2.15.2-r2 \
    taf-spades-v4.2.0-r1 \
    taf-fastqc-v0.12.1-r1 \
    taf-fastp-v1.3.3-r3 \
    taf-seqkit-v2.13.0-r2 \
    taf-busco-v6.0.0-r2 \
    taf-multiqc-v1.35-r2
do
    if ! command -v "$dep" >/dev/null 2>&1; then
        echo "smoke: dependency wrapper not found in PATH: $dep" >&2
        exit 127
    fi
done

TAFFISH_CONTAINER_BACKEND=${TAFFISH_CONTAINER_BACKEND:-podman}
export TAFFISH_CONTAINER_BACKEND
TAF_HISTORY_MODE=${TAF_HISTORY_MODE:-off}
export TAF_HISTORY_MODE

tmpdir=$(mktemp -d "$project_dir/.taf-smoke.XXXXXX")
cleanup() {
    cd "$project_dir" 2>/dev/null || :
    rm -rf "$tmpdir"
}
trap cleanup EXIT INT TERM HUP

cd "$project_dir"

echo "[SMOKE] taf check"
taf check

echo "[SMOKE] taf build"
taf build

flow_cmd="$project_dir/target/taf-rnaseq-denovo-assembly-flow-v0.2.0-r1"
if [ ! -x "$flow_cmd" ]; then
    echo "smoke: built flow command is missing or not executable: $flow_cmd" >&2
    exit 1
fi

echo "[SMOKE] help and version"
"$flow_cmd" --help >/dev/null
"$flow_cmd" --version >/dev/null

run_dir="$tmpdir/run"
mkdir -p "$run_dir"

echo "[SMOKE] rnaseq-denovo-assembly-flow tiny Trinity fixture"
(
    cd "$run_dir"
    "$flow_cmd" \
        --samples "$project_dir/testdata/samples.tsv" \
        --outdir denovo-assembly-out \
        --threads 1 \
        --max-memory 1G \
        --min-contig-len 100 \
        @trinity-assembly-step: --normalize_max_read_cov 50 @:
)
cd "$project_dir"

out="$run_dir/denovo-assembly-out"

echo "[SMOKE] output checks"
test -s "$out/00_inputs/samples.tsv"
test -s "$out/00_inputs/samples.normalized.tsv"
test -s "$out/00_inputs/input_files.tsv"
test -s "$out/01_logs/flow.log"
test -s "$out/01_logs/steps/01_validate_inputs.log"
test -s "$out/01_logs/steps/02_fastqc.S1.log"
test -s "$out/01_logs/steps/03_fastp.log"
test -s "$out/01_logs/steps/04_prepare_assembly_inputs.log"
test -s "$out/01_logs/steps/05_assembly.log"
test -s "$out/01_logs/steps/06_assembly_stats.log"
test -s "$out/01_logs/steps/07_busco.log"
test -s "$out/01_logs/steps/08_multiqc.log"
test -s "$out/02_intermediate/assembly_inputs.tsv"
test -s "$out/03_results/transcripts/assembled_transcripts.fa"
test -s "$out/03_results/transcripts/assembled_transcripts.filtered.fa"
test -s "$out/03_results/assembly_qc/assembly_stats.tsv"
test -s "$out/03_results/assembly_qc/seqkit_stats.tsv"
test -s "$out/03_results/assembly_qc/read_support.tsv"
test -s "$out/03_results/assembly_qc/busco_summary.tsv"
test -s "$out/04_reports/assembly_summary.tsv"
test -s "$out/04_reports/multiqc_report.html"
test -s "$out/04_reports/commands.sh"
test -s "$out/04_reports/versions.tsv"
test -s "$out/04_reports/methods.txt"
test -s "$out/04_reports/flow_summary.tsv"
test -s "$out/run.manifest.json"

grep -F 'taf-trinity-v2.15.2-r2' "$out/04_reports/commands.sh" >/dev/null
grep -F -- '--normalize_max_read_cov 50' "$out/04_reports/commands.sh" >/dev/null
grep -F 'taf-seqkit-v2.13.0-r2' "$out/04_reports/commands.sh" >/dev/null
grep -F 'taf-multiqc-v1.35-r2' "$out/04_reports/commands.sh" >/dev/null
grep -F 'taf-trinity	2.15.2-r2' "$out/04_reports/versions.tsv" >/dev/null
grep -F 'sample_count	2' "$out/04_reports/flow_summary.tsv" >/dev/null
grep -F 'assembler	trinity' "$out/04_reports/flow_summary.tsv" >/dev/null
grep -F 'status	skipped' "$out/03_results/assembly_qc/busco_summary.tsv" >/dev/null
grep -F '"flow": "rnaseq-denovo-assembly-flow"' "$out/run.manifest.json" >/dev/null

filtered_count=$(awk -F '\t' '$1 == "filtered" && $2 == "transcript_count" { print $3 }' "$out/03_results/assembly_qc/assembly_stats.tsv")
if [ "${filtered_count:-0}" -lt 1 ]; then
    echo "smoke: expected at least one filtered transcript, got ${filtered_count:-0}" >&2
    exit 1
fi

if command -v python3 >/dev/null 2>&1; then
    python3 -m json.tool "$out/run.manifest.json" >/dev/null
fi

echo "[SMOKE] existing outdir is refused"
if (
    cd "$run_dir"
    "$flow_cmd" \
        --samples "$project_dir/testdata/samples.tsv" \
        --outdir denovo-assembly-out \
        --threads 1 \
        --max-memory 1G \
        --min-contig-len 100 \
        --no-normalize
) >/dev/null 2>&1; then
    echo "smoke: existing outdir was not refused." >&2
    exit 1
fi

stray=$(find "$run_dir" -mindepth 1 -maxdepth 1 ! -name denovo-assembly-out -print)
if [ -n "$stray" ]; then
    echo "smoke: flow wrote unexpected files outside outdir:" >&2
    printf '%s\n' "$stray" >&2
    exit 1
fi

echo "[SMOKE] ok"
