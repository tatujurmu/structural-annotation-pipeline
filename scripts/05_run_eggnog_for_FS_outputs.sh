#!/bin/bash
#SBATCH --job-name=05_eggnog_for_FS_outputs
#SBATCH --account=project_2014323
#SBATCH --partition=small
#SBATCH --time=14:00:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=30
#SBATCH --mem=128000
#SBATCH --output=../logs/05_eggnog_FS_%j.out
#SBATCH --error=../logs/05_eggnog_FS_%j.err

mkdir -p "../results/${RUN_ID}/05_eggnog_FS"

#===== DEBUGGING HARDCODE ====
RUN_ID=gradu_data_1500_sample_20261201_140953
#============================

# ===== Configuration =====
INPUT_FILE="../results/${RUN_ID}/04_foldseek/all_hits_global_with_FSid.fasta"
OUTPUT_PREFIX="../results/${RUN_ID}/05_eggnog_FS/${RUN_ID}_eggnog_FS_out"


# load modules (provides emapper.py and sets EGGNOG_DATA_DIR)
module load bio-apps/v202603
module load eggnog-mapper/2.1.15
DATA_DIR="${EGGNOG_DATA_DIR}"


#print initialization data
echo "Input file: ${INPUT_FILE}"
echo "Output prefix: ${OUTPUT_PREFIX}"
echo "CPUs: ${SLURM_CPUS_PER_TASK}"
echo "Database directory: ${DATA_DIR}"
echo "Start: $(date)"
echo ""

# check for input file
if [ ! -f "${INPUT_FILE}" ]; then
    echo "Error: Input file not found: ${INPUT_FILE}"
    exit 1
fi

# check for database directory
if [ ! -d "${DATA_DIR}" ]; then
    echo "Error: Database directory not found: ${DATA_DIR}"
    exit 1
fi

# count sequences in input file
echo "Input file info:"
echo "  Size: $(du -h ${INPUT_FILE} | cut -f1)"
echo "  Sequences: $(grep -c '^>' ${INPUT_FILE})"
echo ""

echo "Running eggNOG-mapper2..."
echo ""

emapper.py \
    -i ${INPUT_FILE} \
    -o ${OUTPUT_PREFIX} \
    --data_dir ${DATA_DIR} \
    -m diamond \
    --cpu ${SLURM_CPUS_PER_TASK} \
    --override


#useful debugging
if [ $? -eq 0 ]; then
    echo ""
    echo "eggNOG-mapper2 completed successfully!"
    echo ""
    echo "Output files:"
    ls -lh ${OUTPUT_PREFIX}.* 2>/dev/null || echo "  (check output directory)"
    echo ""
    echo "Results summary:"
    if [ -f "${OUTPUT_PREFIX}.emapper.annotations" ]; then
        echo "  Annotations: $(wc -l < ${OUTPUT_PREFIX}.emapper.annotations) lines"
        echo "  First few results:"
        head -3 ${OUTPUT_PREFIX}.emapper.annotations | tail -2
    fi
else
    echo "eggNOG-mapper2 failed"
    exit 1
fi

echo ""
echo "removing tmp files.."
rm -rf emappertmp* && echo "Cleaned up temp files"
echo "Complete: $(date)"
