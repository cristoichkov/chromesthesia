#!/bin/bash

#SBATCH --job-name=chroma_weights
#SBATCH --partition=ripley
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=10
#SBATCH --mem=16G
#SBATCH --time=01:00:00
#SBATCH --output=methodology/logs/weights_%j.out
#SBATCH --error=methodology/logs/weights_%j.err

set -euo pipefail

cd "$SLURM_SUBMIT_DIR"

export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1
export BLIS_NUM_THREADS=1
export RCPP_PARALLEL_NUM_THREADS=1

echo "Job ID: $SLURM_JOB_ID"
echo "Allocated CPUs: $SLURM_CPUS_PER_TASK"

Rscript methodology/tests/test_hybrid_weights.R

Rscript data-raw/scripts/12_run_hybrid_weights.R
