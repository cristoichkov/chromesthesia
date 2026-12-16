#!/bin/bash

#SBATCH --job-name=chroma_M04
#SBATCH --partition=ripley
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=16
#SBATCH --mem=32G
#SBATCH --time=02:00:00
#SBATCH --output=methodology/logs/M04_%j.out
#SBATCH --error=methodology/logs/M04_%j.err

set -euo pipefail

cd "$SLURM_SUBMIT_DIR"

export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1
export BLIS_NUM_THREADS=1
export RCPP_PARALLEL_NUM_THREADS=1

echo "Job ID: $SLURM_JOB_ID"
echo "CPUs: $SLURM_CPUS_PER_TASK"

# Parallel infrastructure validation

Rscript methodology/tests/test_parallel.R

# Algorithm validation

Rscript methodology/tests/test_saliency_extraction.R

# Parallel extraction

Rscript data-raw/scripts/10_run_saliency_extraction.R
