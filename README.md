# rnaseq-denovo-assembly-flow

`rnaseq-denovo-assembly-flow` is the first subflow in the TAFFISH de novo
RNA-seq route. It starts from FASTQ samples and produces an assembled
transcriptome without using a reference genome or gene annotation.

The r1 path is Trinity-first, with an explicit `--assembler rnaspades`
alternative reserved through `taf-spades`. Trinity is called with
`--no_version_check`, and BUSCO is optional and offline-only: the flow runs
BUSCO only when the user provides a local lineage directory.

Package identity:

- name: `rnaseq-denovo-assembly-flow`
- command: `taf-rnaseq-denovo-assembly-flow`
- kind: `flow`
- version: `0.2.0-r1`
- license: Apache-2.0
- repository: https://github.com/taffish/rnaseq-denovo-assembly-flow

## Flow Position

In reference RNA-seq, `rnaseq-index-flow` prepares transcripts from a genome and
annotation. In a no-reference project, that object does not exist yet. This
flow creates the transcriptome FASTA that downstream de novo expression and
annotation flows can consume.

```text
samples.tsv
-> FastQC / optional fastp
-> Trinity or rnaSPAdes
-> transcript filtering and assembly statistics
-> optional offline BUSCO
-> MultiQC / provenance
```

## Scope

0.2 supports:

- single-end or paired-end FASTQ sample tables
- raw FastQC
- optional fastp trimming
- Trinity transcriptome assembly
- explicit rnaSPAdes alternative through `--assembler rnaspades`
- transcript length filtering
- assembly statistics with SeqKit
- optional offline BUSCO transcriptome QC
- MultiQC and standard TAFFISH provenance files
- optional expert `@:` passthrough slots for each biological tool call

0.2 does not quantify reads, predict ORFs, assign functions, run DE, run
enrichment, or download BUSCO lineages, protein databases, gene sets, references,
or Trinity version metadata at runtime.

## Dependencies

- `taf-trinity = 2.15.2-r2`
- `taf-spades = 4.2.0-r1`
- `taf-fastqc = 0.12.1-r1`
- `taf-fastp = 1.3.3-r3`
- `taf-seqkit = 2.13.0-r2`
- `taf-busco = 6.0.0-r2`
- `taf-multiqc = 1.35-r2`

`taf-busco` is amd64-only upstream and uses container platform emulation on
non-amd64 hosts. BUSCO is optional in this flow.

## Input Formats

Minimal single-end `samples.tsv`:

```text
sample_id	read1	condition
WT_01	reads/WT_01.fq.gz	WT
KO_01	reads/KO_01.fq.gz	KO
```

Minimal paired-end `samples.tsv`:

```text
sample_id	read1	read2	condition	library_layout
WT_01	reads/WT_01_R1.fq.gz	reads/WT_01_R2.fq.gz	WT	paired-end
KO_01	reads/KO_01_R1.fq.gz	reads/KO_01_R2.fq.gz	KO	paired-end
```

Rules:

- `sample_id` must be unique and use only letters, numbers, dots, underscores,
  and hyphens.
- Relative FASTQ paths are resolved relative to `samples.tsv`.
- r1 supports all single-end or all paired-end samples in a run. Mixed layouts
  should be split before assembly.
- BUSCO lineage data, protein databases, and other large resources are not
  downloaded by this flow.

## Usage

```sh
taf-rnaseq-denovo-assembly-flow \
  --samples samples.tsv \
  --outdir denovo-assembly-out \
  --threads 8 \
  --max-memory 32G \
  --trim
```

Tiny or already downsampled test run:

```sh
taf-rnaseq-denovo-assembly-flow \
  --samples samples.tsv \
  --outdir denovo-assembly-out \
  --threads 2 \
  --max-memory 4G \
  --min-contig-len 100 \
  --no-normalize
```

Optional offline BUSCO:

```sh
taf-rnaseq-denovo-assembly-flow \
  --samples samples.tsv \
  --outdir denovo-assembly-out \
  --threads 8 \
  --max-memory 32G \
  --busco-lineage /data/busco/lineages/saccharomycetes_odb12
```

## Parameters

Required input/output:

- `--samples PATH`: tab-delimited FASTQ sample table.
- `--outdir PATH`, `-o PATH`: output directory. Existing directories are refused
  unless `--force` is used.

Common controls:

- `--threads N`, `-t N`: worker threads. Default: `2`.
- `--assembler trinity|rnaspades`: assembler to run. Default: `trinity`.
- `--max-memory SIZE`: assembler memory limit. Default: `4G`.
- `--min-contig-len N`: minimum retained transcript length. Default: `200`.
- `--trim`: run fastp before assembly.
- `--skip-fastqc`: skip raw FASTQ FastQC.
- `--no-normalize`: add Trinity `--no_normalize_reads`.
- `--ss-lib-type none|F|R|FR|RF`: strand-specific library type for Trinity.
- `--busco-lineage PATH`: optional local BUSCO lineage directory.
- `--force`: replace this flow's previous outputs under `--outdir`.

## Advanced Per-Step Passthrough

Most users should rely on the stable parameters above. `0.2.0-r1` also exposes
optional `@step:` slots for native tool parameters that are not modeled by the
flow. They default to empty and only affect the named call site when explicitly
supplied:

```sh
taf-rnaseq-denovo-assembly-flow ... @trinity-assembly-step: --normalize_max_read_cov 50 @:
```

The general syntax is documented in the
[TAFFISH Flow Developer Guide (English)](https://github.com/taffish/taffish-docs/blob/main/en/taf-flow-developer-guide.en.md)
and [TAFFISH Flow 开发者指南（中文）](https://github.com/taffish/taffish-docs/blob/main/zh/taf-flow-developer-guide.cn.md).

| Slot | Native call site |
| --- | --- |
| `@fastqc-pe-step: ... @:` | FastQC for paired-end FASTQ |
| `@fastqc-se-step: ... @:` | FastQC for single-end FASTQ |
| `@fastp-pe-step: ... @:` | fastp paired-end trimming |
| `@fastp-se-step: ... @:` | fastp single-end trimming |
| `@trinity-assembly-step: ... @:` | Trinity transcriptome assembly |
| `@rnaspades-assembly-step: ... @:` | rnaSPAdes transcriptome assembly |
| `@seqkit-filter-step: ... @:` | `seqkit seq` transcript length filtering |
| `@seqkit-stats-step: ... @:` | `seqkit stats` assembly statistics |
| `@busco-step: ... @:` | offline BUSCO transcriptome QC |
| `@multiqc-step: ... @:` | MultiQC report generation |

## Output Layout

```text
denovo-assembly-out/
  00_inputs/
    samples.tsv
    samples.normalized.tsv
    input_files.tsv
  01_logs/
    flow.log
    steps/
  02_intermediate/
    assembly_inputs.tsv
    assembler/
  03_results/
    transcripts/
      assembled_transcripts.fa
      assembled_transcripts.filtered.fa
    assembly_qc/
      assembly_stats.tsv
      seqkit_stats.tsv
      read_support.tsv
      busco_summary.tsv
    fastqc/
    fastp/
  04_reports/
    assembly_summary.tsv
    multiqc_report.html
    commands.sh
    versions.tsv
    methods.txt
    flow_summary.tsv
  run.manifest.json
```

Downstream flows should use:

```text
denovo-assembly-out/03_results/transcripts/assembled_transcripts.filtered.fa
```

## Data Flow and Contracts

1. Validate `samples.tsv` and snapshot normalized inputs.
2. Run raw FastQC unless `--skip-fastqc` is set.
3. Optionally trim reads with fastp.
4. Prepare assembly read lists from all samples.
5. Run Trinity or rnaSPAdes.
6. Filter assembled transcripts and compute SeqKit statistics.
7. Optionally run offline BUSCO when a lineage path is provided.
8. Write MultiQC, commands, versions, methods, summary, and manifest files.

## Resource Notes

De novo assembly is usually the most resource-intensive part of a no-reference
RNA-seq route. `--threads`, `--max-memory`, and Trinity normalization settings
should be chosen before large real runs. For very deep datasets, users can pass
expert Trinity options such as `@trinity-assembly-step: --normalize_max_read_cov
50 @:` while keeping the standard flow interface unchanged.

BUSCO is optional and requires a local lineage directory. The flow deliberately
does not download BUSCO data during normal execution.

## Boundaries

- This flow does not run Salmon quantification. Use
  `rnaseq-denovo-expression-flow` downstream.
- This flow does not predict ORFs or assign functions. Use
  `rnaseq-denovo-annotation-flow` downstream.
- This flow does not do DE or enrichment.
- De novo transcript IDs are assembled transcript features, not known reference
  gene identifiers.
- The flow does not download BUSCO lineages, protein databases, gene sets, or
  references at runtime. The Trinity route also disables Trinity's upstream
  version network check.

## Troubleshooting

- If Trinity temporary files grow too large, reduce input size, increase scratch
  space, or use `@trinity-assembly-step: --normalize_max_read_cov N @:`.
- If BUSCO fails because a lineage is missing, omit `--busco-lineage` or provide
  a local offline BUSCO lineage directory.
- If mixed single-end and paired-end samples are present, split them into
  separate assembly runs before this flow.

## Testing

Run the lightweight smoke test from the app directory:

```sh
tests/smoke.sh
```

Run the formal yeast-backed test when central RNA-seq test data are available:

```sh
tests/formal.sh
```

## Formal Test Data

The formal test can reuse the central yeast SNF2 FASTQ package already used by
the reference RNA-seq flows:

```text
repos/apps/bio/flows/rna-seq/test-data/yeast/data/03_results/
  yeast-snf2-fastq-mini-v1/
```

For de novo formal testing, the flow does not receive yeast genome FASTA or
annotation GFF3. The yeast data are used as a real engineering dataset to
validate execution, output contracts, and reportability. This is not a claim
that yeast de novo assembly is biologically preferable to the reference route.

## License and Citation

TAFFISH app packaging: Apache-2.0.

Upstream software keeps its own license terms. See the dependency app records
for Trinity, SPAdes, FastQC, fastp, SeqKit, BUSCO, and MultiQC license details.
