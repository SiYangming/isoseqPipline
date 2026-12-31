#!/usr/bin/env bash
# gstama filelist → merge
#
# 必填：COLLAPSE_OUT_BASE  FILELIST_OUT_BASE  MERGE_OUT_BASE
# 可选：COLLAPSE_LABELS  FILELIST_CAP=no_cap  FILELIST_PREFIX  BED_PATTERN
#       MERGE_ARGS  TAMA_MERGE_SCRIPT  WRAPPER  PYTHON
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYTHON="${PYTHON:-python3}"
WRAPPER="${WRAPPER:-${SCRIPT_DIR}/../lib/gs_tama.py}"
FILELIST_CAP="${FILELIST_CAP:-no_cap}"
FILELIST_PREFIX="${FILELIST_PREFIX:-tama_merge_sources}"
BED_PATTERN="${BED_PATTERN:-**/*collapsed.bed}"

usage() {
  cat >&2 <<'EOF'
Usage: COLLAPSE_OUT_BASE=... FILELIST_OUT_BASE=... MERGE_OUT_BASE=... \\
       [COLLAPSE_LABELS="minimap2"] bash workflow/isoseq.sh/stages/tama_merge.sh
EOF
}

if [[ -z "${COLLAPSE_OUT_BASE:-}" || ! -d "$COLLAPSE_OUT_BASE" ]]; then
  echo "[ERROR] COLLAPSE_OUT_BASE required" >&2; usage; exit 1
fi
if [[ -z "${FILELIST_OUT_BASE:-}" || -z "${MERGE_OUT_BASE:-}" ]]; then
  echo "[ERROR] FILELIST_OUT_BASE and MERGE_OUT_BASE required" >&2; usage; exit 1
fi
[[ -f "$WRAPPER" ]] || { echo "[ERROR] wrapper not found: $WRAPPER" >&2; exit 1; }

mkdir -p "$FILELIST_OUT_BASE" "$MERGE_OUT_BASE"

if [[ -n "${COLLAPSE_LABELS:-}" ]]; then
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
  merge_cmd=("$PYTHON" "$WRAPPER" merge --filelist "$FILELIST_TSV" --outdir "$MERGE_OUT_BASE" --prefix merged)
  [[ -n "${MERGE_ARGS:-}" ]] && merge_cmd+=(--args="$MERGE_ARGS")
  [[ -n "${TAMA_MERGE_SCRIPT:-}" ]] && merge_cmd+=(--tama-merge-script "$TAMA_MERGE_SCRIPT")
  "${merge_cmd[@]}"
fi

echo "[INFO] gstama filelist→merge done → $MERGE_OUT_BASE"
