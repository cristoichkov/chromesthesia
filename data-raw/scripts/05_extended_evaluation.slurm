#!/bin/bash

#SBATCH --job-name=chroma_ext
#SBATCH --partition=ripley
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=2G
#SBATCH --time=02:00:00
#SBATCH --output=methodology/logs/extended_%j.out
#SBATCH --error=methodology/logs/extended_%j.err

set -euo pipefail

cd "$SLURM_SUBMIT_DIR"

export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1

Rscript methodology/tests/test_extended_metrics.R
Rscript data-raw/scripts/05_run_extended_metrics.R
