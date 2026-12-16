#!/bin/bash

#SBATCH --job-name=chromesthesia
#SBATCH --partition=ripley
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --time=02:00:00
#SBATCH --output=methodology/logs/baseline_%j.out
#SBATCH --error=methodology/logs/baseline_%j.err

set -euo pipefail

cd "$SLURM_SUBMIT_DIR"

export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1

Rscript methodology/tests/test_baseline_methods.R

Rscript data-raw/scripts/03_run_baseline_methods.R
