#!/usr/bin/env bash
set -euo pipefail
# 拉取 isoseq.nf / nf-core/test-datasets (isoseq 分支) 测试数据。
# 必填：DATA_DIR
# 可选：REF_DIR（默认 $DATA_DIR/reference）

BASE="https://raw.githubusercontent.com/nf-core/test-datasets/isoseq"
DATA_DIR=${DATA_DIR:?"DATA_DIR required"}
REF_DIR=${REF_DIR:-"$DATA_DIR/reference"}
SAMPLE_DIR="$DATA_DIR/alz"
mkdir -p "$SAMPLE_DIR" "$REF_DIR"

fetch() {
  local url="$1" dest="$2"
  if [[ -s "$dest" ]]; then
    echo "[INFO] exists $dest"
    return 0
  fi
  echo "[INFO] GET $url"
  curl -fsSL "$url" -o "$dest"
}

fetch "$BASE/testdata/alz.1perc.subreads.10000.bam" "$SAMPLE_DIR/alz.1perc.subreads.10000.subreads.bam"
fetch "$BASE/testdata/alz.1perc.subreads.10000.bam.pbi" "$SAMPLE_DIR/alz.1perc.subreads.10000.subreads.bam.pbi"
fetch "$BASE/testdata/primers.fasta" "$DATA_DIR/primers.fasta"
fetch "$BASE/reference/Homo_sapiens.GRCh38.dna.chromosome.19.fasta" "$REF_DIR/Homo_sapiens.GRCh38.dna.chromosome.19.fasta"
fetch "$BASE/reference/Homo_sapiens.GRCh38.104.chr.13_18_19.gtf" "$REF_DIR/Homo_sapiens.GRCh38.104.chr.13_18_19.gtf"

echo "[INFO] testdata → $DATA_DIR"
echo "  PRIMERS=$DATA_DIR/primers.fasta"
echo "  FASTA=$REF_DIR/Homo_sapiens.GRCh38.dna.chromosome.19.fasta"
echo "  GTF=$REF_DIR/Homo_sapiens.GRCh38.104.chr.13_18_19.gtf"
