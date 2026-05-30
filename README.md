# rnaseq-denovo-assembly-flow

`rnaseq-denovo-assembly-flow` is the first subflow in the TAFFISH de novo
RNA-seq route. It starts from FASTQ samples and produces an assembled
transcriptome without using a reference genome or gene annotation.

The r1 path is Trinity-first, with an explicit `--assembler rnaspades`
alternative reserved through `taf-spades`. Trinity is called with
`--no_version_check`, and BUSCO is optional and offline-only: the flow runs
BUSCO only when the user provides a local lineage directory.

## Why this flow exists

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

## Inputs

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

## Outputs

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

## Formal test data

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

## License

TAFFISH app packaging: Apache-2.0.

Upstream software keeps its own license terms. See the dependency app records
for Trinity, SPAdes, FastQC, fastp, SeqKit, BUSCO, and MultiQC license details.
