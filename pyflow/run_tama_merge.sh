#!/usr/bin/env bash
set -euo pipefail
# gstama filelist → merge
# 必填：COLLAPSE_OUT_BASE  FILELIST_OUT_BASE  MERGE_OUT_BASE
# 可选：COLLAPSE_LABELS  FILELIST_CAP=no_cap  FILELIST_PREFIX  BED_PATTERN
#       MERGE_ARGS  TAMA_MERGE_SCRIPT  WRAPPER  PYTHON

PYTHON=${PYTHON:-"python3"}
WRAPPER=${WRAPPER:-"pyflow/gs_tama.py"}
COLLAPSE_OUT_BASE=${COLLAPSE_OUT_BASE:-""}
FILELIST_OUT_BASE=${FILELIST_OUT_BASE:-""}
MERGE_OUT_BASE=${MERGE_OUT_BASE:-""}
COLLAPSE_LABELS=${COLLAPSE_LABELS:-""}
FILELIST_CAP=${FILELIST_CAP:-"no_cap"}
FILELIST_PREFIX=${FILELIST_PREFIX:-"tama_merge_sources"}
BED_PATTERN=${BED_PATTERN:-"**/*collapsed.bed"}
MERGE_ARGS=${MERGE_ARGS:-""}
TAMA_MERGE_SCRIPT=${TAMA_MERGE_SCRIPT:-""}

if [[ -z "$COLLAPSE_OUT_BASE" || ! -d "$COLLAPSE_OUT_BASE" ]]; then
  echo "[ERROR] COLLAPSE_OUT_BASE required (dir of collapse output subdirs)" >&2
  exit 1
fi
if [[ -z "$FILELIST_OUT_BASE" || -z "$MERGE_OUT_BASE" ]]; then
  echo "[ERROR] FILELIST_OUT_BASE and MERGE_OUT_BASE required" >&2
  exit 1
fi

mkdir -p "$FILELIST_OUT_BASE" "$MERGE_OUT_BASE"

if [[ -n "$COLLAPSE_LABELS" ]]; then
  # shellcheck disable=SC2206
  labels=($COLLAPSE_LABELS)
else
  labels=()
  for d in "$COLLAPSE_OUT_BASE"/*; do
    [[ -d "$d" ]] && labels+=("$(basename "$d")")
  done
fi

FILELIST_TSV="${FILELIST_OUT_BASE}/${FILELIST_PREFIX}.tsv"
: >"$FILELIST_TSV"

for label in "${labels[@]}"; do
  bed_root="$COLLAPSE_OUT_BASE/$label"
  [[ -d "$bed_root" ]] || continue
  prefix="${FILELIST_PREFIX}_${label}"
  echo "[INFO] generating filelist for label=$label -> $bed_root"
  if "$PYTHON" "$WRAPPER" filelist \
    --bed-dir "$bed_root" \
    --cap "$FILELIST_CAP" \
    --outdir "$FILELIST_OUT_BASE" \
    --prefix "$prefix" \
    --pattern "$BED_PATTERN"; then
    tmp="${FILELIST_OUT_BASE}/${prefix}.tsv"
    [[ -s "$tmp" ]] && cat "$tmp" >>"$FILELIST_TSV"
  else
    echo "[WARN] filelist failed for label=$label"
  fi
done

if [[ ! -s "$FILELIST_TSV" ]]; then
  echo "[WARN] empty filelist; skip merge"
  printf 'gstama_merge:\n    gstama: skipped (empty filelist)\n' >"$MERGE_OUT_BASE/versions.yml"
else
  echo "[INFO] running tama_merge on $FILELIST_TSV"
  merge_cmd=("$PYTHON" "$WRAPPER" merge --filelist "$FILELIST_TSV" --outdir "$MERGE_OUT_BASE" --prefix merged)
  [[ -n "$MERGE_ARGS" ]] && merge_cmd+=(--args="$MERGE_ARGS")
  [[ -n "$TAMA_MERGE_SCRIPT" ]] && merge_cmd+=(--tama-merge-script "$TAMA_MERGE_SCRIPT")
  "${merge_cmd[@]}"
fi

echo "[INFO] gstama filelist→merge done → $MERGE_OUT_BASE"
