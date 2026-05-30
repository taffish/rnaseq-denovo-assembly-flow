rnaseq-denovo-assembly-flow 0.1.0-r1

Purpose:
  Assemble a de novo RNA-seq transcriptome from FASTQ samples, then write
  transcript FASTA files, assembly statistics, optional offline BUSCO,
  MultiQC reports, logs, commands, versions, methods, and a manifest.

Flow family role:
  This is a TAFFISH RNA-seq subflow. It is the first step of the de novo
  route when no genome or gene annotation is available. Its filtered
  transcript FASTA is intended for downstream de novo expression and
  annotation flows.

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

Sample table examples:
  Single-end:
    sample_id<TAB>read1<TAB>condition
    WT_01<TAB>reads/WT_01.fq.gz<TAB>WT
    KO_01<TAB>reads/KO_01.fq.gz<TAB>KO

  Paired-end:
    sample_id<TAB>read1<TAB>read2<TAB>condition<TAB>library_layout
    WT_01<TAB>reads/WT_R1.fq.gz<TAB>reads/WT_R2.fq.gz<TAB>WT<TAB>paired-end
    KO_01<TAB>reads/KO_R1.fq.gz<TAB>reads/KO_R2.fq.gz<TAB>KO<TAB>paired-end

Output tree:
  <outdir>/00_inputs/samples.tsv
  <outdir>/00_inputs/samples.normalized.tsv
  <outdir>/00_inputs/input_files.tsv
  <outdir>/01_logs/flow.log
  <outdir>/01_logs/steps/
  <outdir>/02_intermediate/assembly_inputs.tsv
  <outdir>/02_intermediate/assembler/
  <outdir>/03_results/transcripts/assembled_transcripts.fa
  <outdir>/03_results/transcripts/assembled_transcripts.filtered.fa
  <outdir>/03_results/assembly_qc/assembly_stats.tsv
  <outdir>/03_results/assembly_qc/seqkit_stats.tsv
  <outdir>/03_results/assembly_qc/read_support.tsv
  <outdir>/03_results/assembly_qc/busco_summary.tsv
  <outdir>/03_results/fastqc/
  <outdir>/03_results/fastp/
  <outdir>/04_reports/assembly_summary.tsv
  <outdir>/04_reports/multiqc_report.html
  <outdir>/04_reports/commands.sh
  <outdir>/04_reports/versions.tsv
  <outdir>/04_reports/methods.txt
  <outdir>/04_reports/flow_summary.tsv
  <outdir>/run.manifest.json

Downstream:
  rnaseq-denovo-expression-flow can use:
    --transcripts denovo-assembly-out/03_results/transcripts/assembled_transcripts.filtered.fa

  rnaseq-denovo-annotation-flow can use:
    --transcripts denovo-assembly-out/03_results/transcripts/assembled_transcripts.filtered.fa

Dependencies:
  taf-trinity 2.15.2-r2
  taf-spades 4.2.0-r1
  taf-fastqc 0.12.1-r1
  taf-fastp 1.3.3-r3
  taf-seqkit 2.13.0-r2
  taf-busco 6.0.0-r2
  taf-multiqc 1.35-r2

Boundaries:
  r1 is Trinity-first and does not run Salmon quantification, predict ORFs,
  assign functional annotations, run differential expression, or perform
  enrichment. It does not use genome FASTA or gene annotation, and it does
  not download BUSCO lineages, protein databases, gene sets, references, or
  Trinity version metadata at runtime. De novo transcript IDs are assembled
  transcript features, not known reference gene IDs.

Detailed manuals:
  https://github.com/taffish/rnaseq-denovo-assembly-flow

Wrapper options:
  -h, --help       Show this help.
  -v, --version    Show package and command version.
  --compile        Print generated shell code instead of running it.
