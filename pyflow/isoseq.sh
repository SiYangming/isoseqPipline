#!/usr/bin/env bash
# pyflow 主调度器：按 STAGE 串联全流程，等价于本地 bioskills/workflow/isoseq.sh/isoseq.sh
#
# 用法：
#   STAGE=ccs       DATA_DIR=... OUT_BASE=... bash pyflow/isoseq.sh
#   STAGE=lima      ...
#   STAGE=refine    ...
#   STAGE=bamtools  ...
#   STAGE=polyacleanup ...
#   STAGE=minimap2  ...
#   STAGE=ultra     ...
#   STAGE=collapse  ...
#   STAGE=merge     ...
#   STAGE=test      DATA_DIR=... bash pyflow/isoseq.sh   # 下载测试数据并跑全流程
#
# 也支持 ALL=1 一次性跑完全流程：
#   ALL=1 DATA_DIR=... PRIMERS=... FASTA=... GTF=... bash pyflow/isoseq.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYTHON=${PYTHON:-"python3"}

STAGE=${STAGE:-"all"}
ALL=${ALL:-0}

# ---------- 公共参数 ----------
DATA_DIR=${DATA_DIR:-""}
OUT_BASE=${OUT_BASE:-"${DATA_DIR}/output"}
PRIMERS=${PRIMERS:-"${DATA_DIR}/primers.fasta"}
FASTA=${FASTA:-""}
GTF=${GTF:-""}

# ---------- 各 stage 包装器映射 ----------
# 与 pyflow/run_*.sh 一一对应
declare -A STAGE_MAP=(
  [ccs]="run_ccs_analysis.sh"
  [lima]="run_lima_analysis.sh"
  [refine]="run_isoseq3_refine.sh"
  [bamtools]="run_bamtools_convert.sh"
  [polyacleanup]="run_tama_polyacleanup.sh"
  [minimap2]="run_minimap2_align.sh"
  [ultra]="run_ULTRA_align.sh"
  [collapse]="run_gs_tama.sh"
  [merge]="run_tama_merge.sh"
)

# ---------- 依赖检查 ----------
require_var() {
  local name="$1" val="$2"
  if [[ -z "$val" ]]; then
    echo "[ERROR] $name required for stage=$STAGE" >&2
    exit 1
  fi
}

run_stage() {
  local stage="$1"
  local script="${STAGE_MAP[$stage]}"
  if [[ -z "$script" ]]; then
    echo "[ERROR] unknown stage: $stage" >&2
    echo "valid stages: ${!STAGE_MAP[*]} test" >&2
    exit 1
  fi
  local path="$SCRIPT_DIR/$script"
  if [[ ! -f "$path" ]]; then
    echo "[ERROR] wrapper not found: $path" >&2
    exit 1
  fi
  echo "=== [$stage] running $script ==="
  bash "$path"
  echo "=== [$stage] done ==="
}

# ---------- test: 下载数据 + 全流程 ----------
if [[ "$STAGE" == "test" ]]; then
  require_var "DATA_DIR" "$DATA_DIR"
  bash "$SCRIPT_DIR/run_fetch_testdata.sh"
  FASTA="$DATA_DIR/reference/Homo_sapiens.GRCh38.dna.chromosome.19.fasta"
  GTF="$DATA_DIR/reference/Homo_sapiens.GRCh38.104.chr.13_18_19.gtf"
  PRIMERS="$DATA_DIR/primers.fasta"
  DATA_DIR="$DATA_DIR/alz"
  ALL=1
fi

# ---------- 单 stage 模式 ----------
if [[ "$ALL" != "1" ]]; then
  case "$STAGE" in
    ccs)
      require_var "DATA_DIR" "$DATA_DIR"
      require_var "OUT_BASE" "$OUT_BASE"
      ;;
    lima|refine)
      require_var "DATA_DIR" "$DATA_DIR"
      require_var "OUT_BASE" "$OUT_BASE"
      [[ "$STAGE" == "lima" ]] && require_var "PRIMERS" "$PRIMERS"
      ;;
    bamtools|polyacleanup)
      require_var "DATA_DIR" "$DATA_DIR"
      require_var "OUT_BASE" "$OUT_BASE"
      ;;
    minimap2|ultra)
      require_var "DATA_DIR" "$DATA_DIR"
      require_var "OUT_BASE" "$OUT_BASE"
      require_var "FASTA" "$FASTA"
      [[ "$STAGE" == "ultra" ]] && require_var "GTF" "$GTF"
      ;;
    collapse)
      require_var "GENOME_FA" "${GENOME_FA:-$FASTA}"
      require_var "COLLAPSE_BAM_DIRS" "${COLLAPSE_BAM_DIRS:-""}"
      require_var "COLLAPSE_OUT_BASE" "${COLLAPSE_OUT_BASE:-""}"
      ;;
    merge)
      require_var "COLLAPSE_OUT_BASE" "${COLLAPSE_OUT_BASE:-""}"
      require_var "FILELIST_OUT_BASE" "${FILELIST_OUT_BASE:-""}"
      require_var "MERGE_OUT_BASE" "${MERGE_OUT_BASE:-""}"
      ;;
    all)
      ;;
    *)
      echo "[ERROR] unknown stage: $STAGE" >&2
      exit 1
      ;;
  esac
  run_stage "$STAGE"
  exit 0
fi

# ---------- ALL=1: 全流程 ----------
echo "=== FULL PIPELINE ==="
echo "  DATA_DIR=$DATA_DIR"
echo "  OUT_BASE=$OUT_BASE"
echo "  PRIMERS=$PRIMERS"
echo "  FASTA=$FASTA"
echo "  GTF=$GTF"

# Stage 1: CCS
export DATA_DIR OUT_BASE
run_stage ccs

# Stage 2: Lima
export PRIMERS
run_stage lima

# Stage 3: Refine
run_stage refine

# Stage 4: BamTools convert
run_stage bamtools

# Stage 5: polyacleanup
run_stage polyacleanup

# Stage 6: Align (minimap2 + ultra 二选一或都跑)
export FASTA GTF
run_stage minimap2
# run_stage ultra  # 如需 ultra 取消注释

# Stage 7: TAMA collapse
export GENOME_FA="${GENOME_FA:-$FASTA}"
export COLLAPSE_BAM_DIRS="${COLLAPSE_BAM_DIRS:-"${OUT_BASE}/minimap2"}"
export COLLAPSE_OUT_BASE="${COLLAPSE_OUT_BASE:-"${OUT_BASE}/collapse"}"
run_stage collapse

# Stage 8: TAMA merge
export COLLAPSE_OUT_BASE FILELIST_OUT_BASE="${FILELIST_OUT_BASE:-"${OUT_BASE}/filelist"}"
export MERGE_OUT_BASE="${MERGE_OUT_BASE:-"${OUT_BASE}/merge"}"
run_stage merge

echo "=== FULL PIPELINE COMPLETE ==="
