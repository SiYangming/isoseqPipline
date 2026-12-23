# Snakemake workflow: `isoseqPipline`

[![Snakemake](https://img.shields.io/badge/snakemake-≥8.0.0-brightgreen.svg)](https://snakemake.github.io)
[![run with conda](http://img.shields.io/badge/run%20with-conda-3EB049?labelColor=000000&logo=anaconda)](https://docs.conda.io/en/latest/)

Genome annotation with PacBio Iso-Seq (CCS → lima → refine → FLNC → align → TAMA), the Snakemake version of the Nextflow pipeline kept in the same repository ([SiYangming/isoseqPipline](https://github.com/SiYangming/isoseqPipline)).

## Usage

```bash
cd snakemake
bash .test/fetch_testdata.sh
bash run_smk.sh --directory .test --cores 2
```

`exec_mode` in `config/config.yaml`: `native` | `conda` | `docker` | `apptainer`.

`entrypoint`: `isoseq` | `lima` | `isoseq3_refine` | `bamtools_convert` | `map`.

`aligner`: `minimap2` | `ultra`.

Test data URLs are the same as the Nextflow `-profile test` ([nf-core/test-datasets isoseq](https://github.com/nf-core/test-datasets/tree/isoseq)).

## Authors

- Yangming Si

## References

> Köster, J. et al. _Sustainable data analysis with Snakemake_. F1000Research, 2021.
