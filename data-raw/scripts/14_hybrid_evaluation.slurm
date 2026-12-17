#!/bin/bash

#SBATCH --job-name=chroma_eval_M05
#SBATCH --partition=ripley
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=28
#SBATCH --mem=64G
#SBATCH --time=04:00:00
#SBATCH --output=methodology/logs/eval_M05_%j.out
#SBATCH --error=methodology/logs/eval_M05_%j.err

set -euo pipefail

cd "$SLURM_SUBMIT_DIR"

export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1
export BLIS_NUM_THREADS=1
export RCPP_PARALLEL_NUM_THREADS=1

echo "Job ID: $SLURM_JOB_ID"
echo "Allocated CPUs: $SLURM_CPUS_PER_TASK"
echo "Start: $(date)"

Rscript data-raw/scripts/14_evaluate_hybrid.R

echo "End: $(date)"
