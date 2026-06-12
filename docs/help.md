rnaseq-denovo-assembly-flow 0.2.0-r1

Purpose:
  Assemble a de novo RNA-seq transcriptome from FASTQ samples, then write
  transcript FASTA files, assembly statistics, optional offline BUSCO,
  MultiQC reports, logs, commands, versions, methods, and a manifest.

Usage:
  taf-rnaseq-denovo-assembly-flow \
    --samples samples.tsv \
    --outdir denovo-assembly-out \
    [options]

Required inputs:
  --samples PATH
      Tab-delimited FASTQ sample table. Required columns are sample_id and
      read1. Optional read2 enables paired-end mode, and optional condition
      or library_layout columns are copied for provenance. Relative read paths
      are resolved relative to the sample table. r1 supports all single-end or
      all paired-end samples, but not mixed layouts in one run.

Required output:
  --outdir PATH, -o PATH
      Output directory. Existing directories are refused unless --force is set.

Common options:
  --threads N, -t N
      Worker threads for assembler, FastQC, fastp, BUSCO, and MultiQC. Default: 2.

  --assembler trinity|rnaspades
      Assembler to run. Default: trinity. rnaSPAdes is an explicit
      alternative through taf-spades rnaspades.py. Trinity is called with
      --no_version_check so the flow does not attempt an upstream network
      version check during assembly.

  --max-memory SIZE
      Assembler memory limit. Trinity accepts values such as 4G or 32G.
      For rnaSPAdes, this value is converted to integer GB for -m.
      Default: 4G.

  --min-contig-len N
      Minimum assembled transcript length retained in
      assembled_transcripts.filtered.fa. Trinity requires N >= 100. Default: 200.

  --trim
      Run fastp before assembly.

  --skip-fastqc
      Skip raw FASTQ FastQC.

  --no-normalize
      Add Trinity --no_normalize_reads. Useful for tiny tests and already
      downsampled datasets.

  --ss-lib-type none|F|R|FR|RF
      Strand-specific library type passed to Trinity when not none.
      Default: none.

  --busco-lineage PATH
      Optional local BUSCO lineage directory. r1 requires a local path and
      runs BUSCO with --offline. If omitted, BUSCO is recorded as skipped.

  --force
      Replace this flow's previous outputs under --outdir.

Key outputs:
  <outdir>/03_results/transcripts/assembled_transcripts.fa
      Raw assembled transcript FASTA.

  <outdir>/03_results/transcripts/assembled_transcripts.filtered.fa
      Length-filtered transcript FASTA for downstream de novo flows.

  <outdir>/03_results/assembly_qc/assembly_stats.tsv
      Assembly-level summary metrics.

  <outdir>/03_results/assembly_qc/busco_summary.tsv
      Optional offline BUSCO summary when --busco-lineage is supplied.

  <outdir>/04_reports/multiqc_report.html
      FASTQ/trim/assembly QC report.

  <outdir>/04_reports/
      assembly_summary.tsv, commands.sh, versions.tsv, methods.txt,
      flow_summary.tsv, and provenance.

Upstream/downstream:
  Upstream:
    raw FASTQ sample table; no reference genome or annotation is required.

  Downstream:
    rnaseq-denovo-expression-flow and rnaseq-denovo-annotation-flow consume
    assembled_transcripts.filtered.fa.

Advanced step passthrough:
  Optional expert slots for native tool parameters. They default to empty
  and are not needed for normal use.

  @fastqc-pe-step: ... @: FastQC for paired-end FASTQ.
  @fastqc-se-step: ... @: FastQC for single-end FASTQ.
  @fastp-pe-step: ... @: fastp paired-end trimming.
  @fastp-se-step: ... @: fastp single-end trimming.
  @trinity-assembly-step: ... @: Trinity transcriptome assembly.
  @rnaspades-assembly-step: ... @: rnaSPAdes transcriptome assembly.
  @seqkit-filter-step: ... @: seqkit transcript length filtering.
  @seqkit-stats-step: ... @: seqkit assembly statistics.
  @busco-step: ... @: offline BUSCO transcriptome QC.
  @multiqc-step: ... @: MultiQC report generation.

Sample table examples:
  Single-end:
    sample_id<TAB>read1<TAB>condition
    WT_01<TAB>reads/WT_01.fq.gz<TAB>WT
    KO_01<TAB>reads/KO_01.fq.gz<TAB>KO

  Paired-end:
    sample_id<TAB>read1<TAB>read2<TAB>condition<TAB>library_layout
    WT_01<TAB>reads/WT_R1.fq.gz<TAB>reads/WT_R2.fq.gz<TAB>WT<TAB>paired-end
    KO_01<TAB>reads/KO_R1.fq.gz<TAB>reads/KO_R2.fq.gz<TAB>KO<TAB>paired-end

Boundaries:
  r1 is Trinity-first and does not run Salmon quantification, predict ORFs,
  assign functional annotations, run differential expression, or perform
  enrichment. It does not use genome FASTA or gene annotation, and it does
  not download BUSCO lineages, protein databases, gene sets, references, or
  Trinity version metadata at runtime. De novo transcript IDs are assembled
  transcript features, not known reference gene IDs.

Detailed documentation:
  https://github.com/taffish/rnaseq-denovo-assembly-flow

Wrapper options:
  -h, --help       Show this help.
  -v, --version    Show package and command version.
  --compile        Print generated shell code instead of running it.
