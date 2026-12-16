#!/bin/bash

#SBATCH --job-name=chroma_spatial
#SBATCH --partition=ripley
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=2G
#SBATCH --time=02:00:00
#SBATCH --output=methodology/logs/spatial_%j.out
#SBATCH --error=methodology/logs/spatial_%j.err

set -euo pipefail

cd "$SLURM_SUBMIT_DIR"

export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1

Rscript methodology/tests/test_spatial_metrics.R

Rscript data-raw/scripts/06_run_spatial_metrics.R
