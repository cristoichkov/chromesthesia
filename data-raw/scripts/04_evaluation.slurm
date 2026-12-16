#!/bin/bash

#SBATCH --job-name=chroma_eval
#SBATCH --partition=ripley
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --time=02:00:00
#SBATCH --output=methodology/logs/evaluation_%j.out
#SBATCH --error=methodology/logs/evaluation_%j.err

set -euo pipefail

cd "$SLURM_SUBMIT_DIR"

export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1

Rscript methodology/tests/test_palette_metrics.R
Rscript data-raw/scripts/04_run_palette_metrics.R
