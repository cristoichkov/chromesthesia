#!/bin/bash

#SBATCH --job-name=chroma_eval_all
#SBATCH --partition=ripley
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --time=02:00:00
#SBATCH --output=methodology/logs/unified_%j.out
#SBATCH --error=methodology/logs/unified_%j.err

set -euo pipefail

cd "$SLURM_SUBMIT_DIR"

export CHROMESTHESIA_MAX_METHOD="M03"
export CHROMESTHESIA_EVAL_DIR="data-raw/experiments/unified_evaluation"
export OMP_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1

Rscript methodology/tests/test_evaluation_engine.R

Rscript data-raw/scripts/09_run_evaluation_engine.R
