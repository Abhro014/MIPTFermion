#!/bin/bash


#PBS -N MIPT_AG
#PBS -l nodes=newton10:ncpus=1
#PBS -l walltime=24:00:00
#PBS -j oe
#PBS -o output.txt
#PBS -e error.log


# Project directory
PROJECT_ROOT="$(cd "${PBS_O_WORKDIR:-$(dirname "$0")}" && pwd)"

# Move to project directory
cd "${PROJECT_ROOT}"


module load julia/1.11.5

export JULIA_NUM_THREADS=1

mkdir -p "${PROJECT_ROOT}/data/cache"
mkdir -p "${PROJECT_ROOT}/results/{fits,plots,simulations,consolidated_plots}"


julia --project="${PROJECT_ROOT}" -e '
    using Pkg
    Pkg.instantiate()
'


run_julia() {
    SCRIPT="$1"

    echo ""
    echo "--------------------------------------------"
    echo "Running: ${SCRIPT}"
    echo "Started: $(date)"
    echo "--------------------------------------------"

    julia --project="${PROJECT_ROOT}" \
          "${PROJECT_ROOT}/${SCRIPT}"

    echo "Completed: ${SCRIPT}"
    echo "Finished: $(date)"
}

# Execute your Julia files in the desired order


run_julia "run.jl"



# ============================================================
# COMPLETION
# ============================================================

echo ""
echo "============================================"
echo "ALL JULIA SCRIPTS COMPLETED SUCCESSFULLY"
echo "Finished: $(date)"
echo "============================================"
