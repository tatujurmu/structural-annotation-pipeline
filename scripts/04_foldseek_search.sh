#!/bin/bash
#SBATCH --job-name=04_foldseek_search
#SBATCH --account=project_2014323
#SBATCH --partition=gpumedium
#SBATCH --time=02:00:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=60
#SBATCH --gres=gpu:gh200:1
#SBATCH --mem=217086
#SBATCH --output=../logs/TEST_04_foldseek_search_%j.out
#SBATCH --error=../logs/TEST_04_foldseek_search_%j.err
#SBATCH --mail-type=END

echo " ===== Code starts ===== "
cat $0 | tee /dev/stderr
echo
echo " ===== Code ends ===== "



module load bio-apps/v202603
module load foldseek/10-941cd33

#FOLDSEEK_DB path hardcoded, since launching GPU-job from CPU-node causes PATH problems
echo "======== debugging db ========="
echo "first FOLDSEEK_DB is: ${FOLDSEEK_DB}"

FOLDSEEK_DB="/dataset/project_2020345/foldseek/foldseek_databases_05102026"

echo "after updating"
echo "now FOLDSEEK_DB is: ${FOLDSEEK_DB}"

echo "===================================="

export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK

FOLDSEEK_BIN="/appl/soft/manual/bio/aarch64/spackenvs/bapps_v202603/install_dir/neoverse_v2/gcc-14.3.0/foldseek-10-941cd33-jkifiy/bin/foldseek"
#FOLDSEEK_BIN="foldseek"

### ===== PATHS ========

# ==== hardcode for debugging ====
RUN_ID=gradu_data_1500_sample_20261201_140953
# ==== =====

INPUT_PDB_FOLDER="../results/${RUN_ID}/03_colabfold_structure/rank001_filtered"
OUTPUT_DIR="../results/${RUN_ID}/04_foldseek"
QUERY_DB="$TMPDIR/query_db/qdb"
TMP_ROOT="$TMPDIR/tmp"

mkdir -p "${OUTPUT_DIR}" "$TMPDIR/query_db" "${TMP_ROOT}"

TARGET_DB_LIST=(
  "afdb50"
  "afdb_swissprot"
  "esmatlas30"
  "pdb"
  "bfvd"
  )

# CREATE QUERY DB (once)
"${FOLDSEEK_BIN}" createdb "${INPUT_PDB_FOLDER}"/*.pdb "${QUERY_DB}"

# ============ LOOP THROUGH DBs ==============
for TARGET_DB in "${TARGET_DB_LIST[@]}"; do
    echo "============================================"
    echo " Processing target DB: ${TARGET_DB}"
    echo "============================================"

    #add "_pad" for database for GPU search DBs
    TARGET_DB_PATH="${FOLDSEEK_DB}/${TARGET_DB}_pad"
    ALN_OUT="$TMPDIR/aln_${TARGET_DB}"
    TMP_DIR_DB="${TMP_ROOT}/${TARGET_DB}"

    mkdir -p "${TMP_DIR_DB}"

    # SEARCH (GPU-accelerated ungapped prefilter, then TM-align on survivors)
    "${FOLDSEEK_BIN}" search \
        "${QUERY_DB}" \
        "${TARGET_DB_PATH}" \
        "${ALN_OUT}" \
        "${TMP_DIR_DB}" \
        --threads "${SLURM_CPUS_PER_TASK}" \
        --alignment-type 1 \
        --gpu 1 \
        --max-seqs 5000 \
        --max-accept 300 \
        -e 10 \
        -a

    echo " -- search completed (${TARGET_DB}) --"

    # CONVERTALIS -> TSV (scores, with header)
    "${FOLDSEEK_BIN}" convertalis \
        "${QUERY_DB}" \
        "${TARGET_DB_PATH}" \
        "${ALN_OUT}" \
        "${OUTPUT_DIR}/results_${TARGET_DB}_${RUN_ID}.tsv" \
        --format-mode 4 \
        --format-output query,target,prob,alntmscore,qtmscore,ttmscore,lddt,fident,alnlen,evalue,bits,qcov,tcov

    echo " -- convertalis (scores) done (${TARGET_DB}) --"

    # CONVERTALIS -> TSV (sequences, no header)
    "${FOLDSEEK_BIN}" convertalis \
        "${QUERY_DB}" \
        "${TARGET_DB_PATH}" \
        "${ALN_OUT}" \
        "${OUTPUT_DIR}/hits_${TARGET_DB}.tsv" \
        --format-output "query,theader,tseq"

    echo " -- convertalis (sequences) done (${TARGET_DB}) --"

    # free $TMPDIR between DBs to avoid accumulating 5 DBs' worth of search tmp data
    rm -rf "${TMP_DIR_DB}" "${ALN_OUT}"*
done

echo "ALL DATABASES PROCESSED"
