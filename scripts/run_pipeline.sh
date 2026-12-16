#!/bin/bash

INPUT_FILE=$(ls ../data/raw/*.fasta 2>/dev/null | head -1)
STEM=$(basename "${INPUT_FILE}" .fasta)
export RUN_ID="${STEM}_$(date +%Y%m%d_%H%M%S)"
LOG_DIR="../logs/${RUN_ID}"
mkdir -p "${LOG_DIR}"
echo "pipeline started — RUN_ID: ${RUN_ID}"
echo "logs → ${LOG_DIR}"

j0=$(sbatch --output="${LOG_DIR}/00_preprocess_and_number_%j.out" --error="${LOG_DIR}/00_preprocess_and_number_%j.err" 00_preprocess_and_number.sh | awk '{print $4}')

j1=$(sbatch --dependency=afterok:$j0 --output="${LOG_DIR}/01_eggnog_%j.out" --error="${LOG_DIR}/01_eggnog_%j.err" 01_eggnog_mapper.sh | awk '{print $4}')

jf1=$(sbatch --dependency=afterok:$j1 --output="${LOG_DIR}/01_filter_eggnog_%j.out" --error="${LOG_DIR}/01_filter_eggnog_%j.err" 01_filter_post_eggnog.sh | awk '{print $4}')

j2=$(sbatch --dependency=afterok:$jf1 --output="${LOG_DIR}/02_CF_MSA_%a_%A.out" --error="${LOG_DIR}/02_CF_MSA_%a_%A.err" 02_CF_MSA_step.sh | awk '{print $4}')

j3=$(sbatch --dependency=afterok:$j2 --output="${LOG_DIR}/03_CF_AF2_%j.out" --error="${LOG_DIR}/03_CF_AF2_%j.err" 03_CF_AF2_step.sh | awk '{print $4}')

jf3=$(sbatch --dependency=afterok:$j3 --output="${LOG_DIR}/03_filter_CF_%j.out" --error="${LOG_DIR}/03_filter_CF_%j.err" 03_filter_post_CF.sh | awk '{print $4}')

j4=$(sbatch --dependency=afterok:$jf3 --output="${LOG_DIR}/04_foldseek_search_%j.out" --error="${LOG_DIR}/04_foldseek_search_%j.err" 04_foldseek_search.sh | awk '{print $4}')

jf4=$(sbatch --dependency=afterok:$j4 --output="${LOG_DIR}/04_filter_and_add_FSid_%j.out" --error="${LOG_DIR}/04_filter_and_add_FSid_%j.err" 04_filter_and_add_FSid.sh | awk '{print $4}')

j5=$(sbatch --dependency=afterok:$jf4 --output="${LOG_DIR}/05_eggnog_FS_%j.out" --error="${LOG_DIR}/05_eggnog_FS_%j.err" 05_run_eggnog_for_FS_outputs.sh | awk '{print $4}')

echo "Pipeline submitted — you can safely disconnect."
echo "Main jobs:        $j0 $j1 $j2 $j3 $j4 $j5"
echo "Pre/Filter jobs:  $jf1 $jf3 $jf4"


