#!/bin/bash

#SBATCH --job-name=chroma_bench_M05
#SBATCH --partition=ripley
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=10
#SBATCH --mem=16G
#SBATCH --time=02:00:00
#SBATCH --output=methodology/logs/bench_M05_%j.out
#SBATCH --error=methodology/logs/bench_M05_%j.err

set -euo pipefail

cd "$SLURM_SUBMIT_DIR"

export CHROMESTHESIA_MAX_METHOD="M05"
export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1
export BLIS_NUM_THREADS=1
export RCPP_PARALLEL_NUM_THREADS=1

export CHROMESTHESIA_EVAL_DIR="data-raw/experiments/unified_evaluation_M05"

echo "Job ID: $SLURM_JOB_ID"
echo "Output: $CHROMESTHESIA_EVAL_DIR"
echo "Start: $(date)"

Rscript methodology/tests/test_evaluation_engine.R

Rscript data-raw/scripts/09_run_evaluation_engine.R

echo "End: $(date)"
