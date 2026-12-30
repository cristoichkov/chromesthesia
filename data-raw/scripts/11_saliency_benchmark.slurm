#!/bin/bash

#SBATCH --job-name=chroma_eval_M04
#SBATCH --partition=ripley
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=10
#SBATCH --mem=16G
#SBATCH --time=02:00:00
#SBATCH --output=methodology/logs/eval_M04_%j.out
#SBATCH --error=methodology/logs/eval_M04_%j.err

set -euo pipefail

cd "$SLURM_SUBMIT_DIR"

export CHROMESTHESIA_MAX_METHOD="M04"
export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1
export BLIS_NUM_THREADS=1
export RCPP_PARALLEL_NUM_THREADS=1

export CHROMESTHESIA_EVAL_DIR="data-raw/experiments/unified_evaluation_M04"

echo "Job ID: $SLURM_JOB_ID"
echo "Allocated CPUs: $SLURM_CPUS_PER_TASK"
echo "Output directory: $CHROMESTHESIA_EVAL_DIR"

# Verify parallel engine before execution

grep -q 'evaluations <- future_map' \
  data-raw/scripts/09_run_evaluation_engine.R

grep -q 'CHROMESTHESIA_EVAL_DIR' \
  data-raw/scripts/09_run_evaluation_engine.R

# Integration tests

Rscript methodology/tests/test_evaluation_engine.R

# Unified parallel evaluation

Rscript data-raw/scripts/09_run_evaluation_engine.R

# Controlled comparison

Rscript data-raw/scripts/11_compare_saliency.R

echo "M04 parallel benchmark: PASS"
