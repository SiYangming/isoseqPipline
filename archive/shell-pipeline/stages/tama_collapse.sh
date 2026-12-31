#!/usr/bin/env bash
# gstama collapse：对 COLLAPSE_BAM_DIRS 下 BAM/SAM 跑 tama_collapse。
#
# 必填：GENOME_FA  COLLAPSE_BAM_DIRS  COLLAPSE_OUT_BASE
# 可选：COLLAPSE_LABELS  COLLAPSE_ARGS  COLLAPSE_CPU  TAMA_COLLAPSE_SCRIPT  SAMTOOLS_BIN
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../../scripts/batch_parallel.sh
source "${SCRIPT_DIR}/../../../scripts/batch_parallel.sh"

PYTHON="${PYTHON:-python3}"
WRAPPER="${WRAPPER:-${SCRIPT_DIR}/../lib/gs_tama.py}"
: "${COLLAPSE_ARGS:=-b BAM}"
COLLAPSE_CPU="${COLLAPSE_CPU:-$(batch_default_jobs)}"

usage() {
  cat >&2 <<'EOF'
Usage:
  GENOME_FA=genome.fa \\
  COLLAPSE_BAM_DIRS="align_a align_b" \\
  [COLLAPSE_LABELS="ultra minimap2"] \\
  COLLAPSE_OUT_BASE=... \\
  bash workflow/isoseq.sh/stages/tama_collapse.sh
EOF
}

if [[ -z "${GENOME_FA:-}" || ! -e "$GENOME_FA" ]]; then
  echo "[ERROR] GENOME_FA required" >&2; usage; exit 1
fi
if [[ -z "${COLLAPSE_BAM_DIRS:-}" ]]; then
  echo "[ERROR] COLLAPSE_BAM_DIRS required (space-separated BAM roots)" >&2; usage; exit 1
fi
if [[ -z "${COLLAPSE_OUT_BASE:-}" ]]; then
  echo "[ERROR] COLLAPSE_OUT_BASE required" >&2
  usage; exit 1
fi
[[ -f "$WRAPPER" ]] || { echo "[ERROR] wrapper not found: $WRAPPER" >&2; exit 1; }

mkdir -p "$COLLAPSE_OUT_BASE"
COLLAPSE_CMD_FILE="${COLLAPSE_CMD_FILE:-${COLLAPSE_OUT_BASE}/collapse_commands.txt}"
: >"$COLLAPSE_CMD_FILE"

# shellcheck disable=SC2206
dirs=($COLLAPSE_BAM_DIRS)
if [[ -n "${COLLAPSE_LABELS:-}" ]]; then
  # shellcheck disable=SC2206
  labels=($COLLAPSE_LABELS)
else
  labels=()
  for d in "${dirs[@]}"; do labels+=("$(basename "$d")"); done
fi
if [[ ${#labels[@]} -ne ${#dirs[@]} ]]; then
  echo "[ERROR] COLLAPSE_LABELS count must match COLLAPSE_BAM_DIRS" >&2
  exit 1
fi

for i in "${!dirs[@]}"; do
  src_dir="${dirs[$i]}"
  label="${labels[$i]}"
  [[ -d "$src_dir" ]] || { echo "[WARN] skip missing BAM dir: $src_dir"; continue; }
  mkdir -p "$COLLAPSE_OUT_BASE/$label"
  while IFS= read -r -d '' bam; do
    sample="$(basename "${bam%.*}")"
    outdir="$COLLAPSE_OUT_BASE/$label/$sample"
    mkdir -p "$outdir"
    cmd=("$PYTHON" "$WRAPPER" collapse --bam "$bam" --fasta "$GENOME_FA" --outdir "$outdir")
    [[ -n "$COLLAPSE_ARGS" ]] && cmd+=(--args="$COLLAPSE_ARGS")
    [[ -n "${TAMA_COLLAPSE_SCRIPT:-}" ]] && cmd+=(--tama-collapse-script "$TAMA_COLLAPSE_SCRIPT")
    [[ -n "${SAMTOOLS_BIN:-}" ]] && cmd+=(--samtools-bin "$SAMTOOLS_BIN")
    printf '%q ' "${cmd[@]}" >>"$COLLAPSE_CMD_FILE"
    printf '\n' >>"$COLLAPSE_CMD_FILE"
  done < <(find "$src_dir" -type f \( -name '*.bam' -o -name '*.sam' \) -print0)
done

if [[ -s "$COLLAPSE_CMD_FILE" ]]; then
  batch_run_cmdfile "$COLLAPSE_CMD_FILE" "$COLLAPSE_CPU"
else
  echo "[WARN] no BAM/SAM found under COLLAPSE_BAM_DIRS"
fi

echo "[INFO] gstama collapse done → $COLLAPSE_OUT_BASE"
