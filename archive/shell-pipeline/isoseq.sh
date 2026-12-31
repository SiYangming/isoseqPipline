#!/usr/bin/env bash
# isoseq.sh — PacBio Iso-Seq shell pipeline (ccs → lima → refine → FLNC → align → TAMA)
# Aligns with SiYangming/isoseq.nf default entrypoint=isoseq.
# Usage:
#   DATA_DIR=... PRIMERS=... FASTA=... [GTF=...] [ALIGNER=minimap2|ultra] \
#     OUTDIR=out STAGE=all|fetch_testdata,pbccs,... THREADS=8 \
#     bash workflow/isoseq.sh/isoseq.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUTDIR="${OUTDIR:-./isoseq_out}"
STAGE="${STAGE:-all}"
THREADS="${THREADS:-8}"
CHUNK_TOTAL="${CHUNK_TOTAL:-1}"
ALIGNER="${ALIGNER:-minimap2}"
CPUS_PER_TASK="${CPUS_PER_TASK:-$THREADS}"

mkdir -p "$OUTDIR"
OUTDIR="$(cd "$OUTDIR" && pwd)"

run_one() {
  local s="$1"
  case "$s" in
    fetch_testdata)
      DATA_DIR="${DATA_DIR:-$OUTDIR/testdata}"
      DATA_DIR="$DATA_DIR" bash "$HERE/stages/fetch_testdata.sh"
      export DATA_DIR PRIMERS="${PRIMERS:-$DATA_DIR/primers.fasta}"
      export FASTA="${FASTA:-$DATA_DIR/reference/Homo_sapiens.GRCh38.dna.chromosome.19.fasta}"
      export GTF="${GTF:-$DATA_DIR/reference/Homo_sapiens.GRCh38.104.chr.13_18_19.gtf}"
      export CHUNK_TOTAL="${CHUNK_TOTAL:-5}"
      export ALIGNER="${ALIGNER:-ultra}"
      export THREADS="${THREADS:-2}"
      export CPUS_PER_TASK="${CPUS_PER_TASK:-$THREADS}"
      ;;
    pbccs)
      : "${DATA_DIR:?DATA_DIR required (sample dirs with *.subreads.bam)}"
      DATA_DIR="$DATA_DIR" OUT_BASE="$OUTDIR/pbccs" \
        CHUNK_TOTAL="$CHUNK_TOTAL" CPUS_PER_TASK="$CPUS_PER_TASK" \
        bash "$HERE/stages/pbccs.sh"
      ;;
    lima)
      : "${PRIMERS:?PRIMERS required}"
      DATA_DIR="${DATA_DIR_LIMA:-$OUTDIR/pbccs}" OUT_BASE="$OUTDIR/lima" \
        PRIMERS="$PRIMERS" CPUS_PER_TASK="$CPUS_PER_TASK" \
        bash "$HERE/stages/lima.sh"
      ;;
    refine)
      : "${PRIMERS:?PRIMERS required}"
      DATA_DIR="${DATA_DIR_REFINE:-$OUTDIR/lima}" OUT_BASE="$OUTDIR/isoseq3" \
        PRIMERS="$PRIMERS" CPUS_PER_TASK="$CPUS_PER_TASK" \
        bash "$HERE/stages/refine.sh"
      ;;
    bamtools)
      DATA_DIR="${DATA_DIR_BAMTOOLS:-$OUTDIR/isoseq3}" OUT_BASE="$OUTDIR/bamtools" \
        FORMAT="${FORMAT:-fasta}" \
        bash "$HERE/stages/bamtools.sh"
      ;;
    polyacleanup)
      DATA_DIR="${DATA_DIR_POLYA:-$OUTDIR/bamtools}" OUT_BASE="$OUTDIR/gstama_polya" \
        bash "$HERE/stages/polyacleanup.sh"
      ;;
    minimap2)
      : "${FASTA:?FASTA required}"
      DATA_DIR="${DATA_DIR_ALIGN:-$OUTDIR/gstama_polya}" OUT_BASE="$OUTDIR/minimap2" \
        REFERENCE="$FASTA" CPUS_PER_TASK="$CPUS_PER_TASK" \
        bash "$HERE/stages/minimap2.sh"
      ;;
    ultra)
      : "${FASTA:?FASTA required}"
      : "${GTF:?GTF required for ALIGNER=ultra}"
      DATA_DIR="${DATA_DIR_ALIGN:-$OUTDIR/gstama_polya}" OUT_BASE="$OUTDIR/ultra" \
        REFERENCE_FA="$FASTA" GTF="$GTF" CPUS_PER_TASK="$CPUS_PER_TASK" \
        ULTRA_ALIGN_ARGS="${ULTRA_ALIGN_ARGS:---isoseq}" \
        bash "$HERE/stages/ultra.sh"
      ;;
    tama_collapse)
      : "${FASTA:?FASTA required}"
      if [[ "$ALIGNER" == "ultra" ]]; then
        COLLAPSE_BAM_DIRS="${COLLAPSE_BAM_DIRS:-$OUTDIR/ultra}"
        COLLAPSE_LABELS="${COLLAPSE_LABELS:-ultra}"
      else
        COLLAPSE_BAM_DIRS="${COLLAPSE_BAM_DIRS:-$OUTDIR/minimap2}"
        COLLAPSE_LABELS="${COLLAPSE_LABELS:-minimap2}"
      fi
      GENOME_FA="$FASTA" COLLAPSE_BAM_DIRS="$COLLAPSE_BAM_DIRS" \
        COLLAPSE_LABELS="$COLLAPSE_LABELS" \
        COLLAPSE_OUT_BASE="$OUTDIR/gstama_collapse" \
        bash "$HERE/stages/tama_collapse.sh"
      ;;
    tama_merge)
      COLLAPSE_OUT_BASE="${COLLAPSE_OUT_BASE:-$OUTDIR/gstama_collapse}" \
        FILELIST_OUT_BASE="$OUTDIR/gstama_filelist" \
        MERGE_OUT_BASE="$OUTDIR/gstama_merge" \
        bash "$HERE/stages/tama_merge.sh"
      ;;
    *)
      echo "[ERROR] unknown stage: $s" >&2
      exit 1
      ;;
  esac
}

align_stage() {
  if [[ "$ALIGNER" == "ultra" ]]; then
    echo "ultra"
  else
    echo "minimap2"
  fi
}

if [[ "$STAGE" == "all" ]]; then
  run_one pbccs
  run_one lima
  run_one refine
  run_one bamtools
  run_one polyacleanup
  run_one "$(align_stage)"
  run_one tama_collapse
  run_one tama_merge
elif [[ "$STAGE" == "test" ]]; then
  CHUNK_TOTAL="${CHUNK_TOTAL:-5}"
  ALIGNER="${ALIGNER:-ultra}"
  THREADS="${THREADS:-2}"
  CPUS_PER_TASK="$THREADS"
  run_one fetch_testdata
  run_one pbccs
  run_one lima
  run_one refine
  run_one bamtools
  run_one polyacleanup
  run_one "$(align_stage)"
  run_one tama_collapse
  run_one tama_merge
else
  IFS=',' read -r -a ss <<< "$STAGE"
  for s in "${ss[@]}"; do
    s=$(echo "$s" | tr -d ' ')
    [[ -n "$s" ]] && run_one "$s"
  done
fi
echo "done → $OUTDIR"
