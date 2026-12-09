#!/bin/bash
#SBATCH --job-name=04_foldseek_search
#SBATCH --account=project_2014323
#SBATCH --partition=gpumedium
#SBATCH --time=02:00:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=72
#SBATCH --gres=gpu:gh200:1
#SBATCH --mem=100000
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

RUN_ID="gradu_data_1500_sample_20261201_140953"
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

    TARGET_DB_PATH="${FOLDSEEK_DB}/${TARGET_DB}"
    ALN_OUT="$TMPDIR/aln_${TARGET_DB}"
    TMP_DIR_DB="${TMP_ROOT}/${TARGET_DB}"

    mkdir -p "${TMP_DIR_DB}"

    # SEARCH (exhaustive, skips prefilter -- no GPU benefit here)
    "${FOLDSEEK_BIN}" search \
        "${QUERY_DB}" \
        "${TARGET_DB_PATH}" \
        "${ALN_OUT}" \
        "${TMP_DIR_DB}" \
        --threads "${SLURM_CPUS_PER_TASK}" \
        --alignment-type 1 \
        --exhaustive-search 1 \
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
echo " "

# ================================
# POST-PROCESSING: filtering with qtmscore + fident
# ================================
echo "Starting post-processing at: $(date)"

module load python-data/3.12-20.04
python3 << EOF
import pandas as pd
import os

output_dir = "${OUTPUT_DIR}"
run_id     = "${RUN_ID}"
dbs        = ["afdb50", "afdb_swissprot", "esmatlas30", "pdb", "bfvd"]

METRICS_COLS = [
    "query", "target", "prob", "alntmscore", "qtmscore",
    "ttmscore", "lddt", "fident", "alnlen", "evalue",
    "bits", "qcov", "tcov"
]
SEQ_COLS = ["query", "theader", "tseq"]

def count_leading_hash_lines(path, max_check=10):
    count = 0
    with open(path) as f:
        for line in f:
            if count >= max_check or not line.startswith("#"):
                break
            count += 1
    return count

raw_tables = []

for db in dbs:
    metrics_file = os.path.join(output_dir, f"results_{db}_{run_id}.tsv")
    seq_file     = os.path.join(output_dir, f"hits_{db}.tsv")

    if not os.path.exists(metrics_file) or not os.path.exists(seq_file):
        print(f"[WARN] Missing files for {db}, skipping")
        continue

    header_lines = count_leading_hash_lines(metrics_file)
    df_metrics = pd.read_csv(metrics_file, sep="\t", names=METRICS_COLS, skiprows=header_lines)
    df_seq     = pd.read_csv(seq_file,     sep="\t", names=SEQ_COLS)

    df_combined = df_metrics.join(df_seq[["theader", "tseq"]])
    df_combined["source_db"] = db

    print(f"[{db}] hits loaded: {len(df_combined)}")
    raw_tables.append(df_combined)

# ---- combine everything into one raw table ----
df_all_raw = pd.concat(raw_tables, ignore_index=True)
raw_tsv = os.path.join(output_dir, "all_hits_raw.tsv")
df_all_raw.to_csv(raw_tsv, sep="\t", index=False)
print(f"Raw combined hits saved -> {raw_tsv}  ({len(df_all_raw)} hits)")

# ---- filter once, globally: qtmscore + fident ----
df_filtered = df_all_raw[
    (df_all_raw["qtmscore"] >= 0.5) &
    (df_all_raw["fident"]   <= 0.4)
].copy()

print(f"Hits after filtering: {len(df_filtered)}")

if df_filtered.empty:
    print("No hits passed filters.")
else:
    df_filtered = df_filtered.sort_values(
        ["query", "qtmscore", "lddt"], ascending=[True, False, False]
    ).reset_index(drop=True)

    filtered_tsv = os.path.join(output_dir, "all_hits_global.tsv")
    df_filtered.to_csv(filtered_tsv, sep="\t", index=False)
    print(f"Filtered hits saved -> {filtered_tsv}  ({len(df_filtered)} hits)")

    # ---- FASTA: one entry per hit ----
    global_fasta = os.path.join(output_dir, "best_hits_global.fasta")
    with open(global_fasta, "w") as fa:
        for i, row in df_filtered.iterrows():
            if pd.notna(row.get("tseq")) and str(row["tseq"]).strip():
                header = (
                    f">{row['query']}_{i}"
                    f"|{row.get('theader', 'no_header')}"
                    f"|db={row['source_db']}"
                    f"|qtm={row['qtmscore']:.3f}"
                    f"|lddt={row['lddt']:.3f}"
                    f"|prob={row['prob']:.3f}"
                    f"|fident={row['fident']:.3f}"
                )
                fa.write(header + "\n")
                fa.write(str(row["tseq"]).strip() + "\n")
    print(f"FASTA saved -> {global_fasta}  ({len(df_filtered)} entries)")

    print("\n===== SUMMARY: all hits =====")
    summary_cols = ["query", "source_db", "qtmscore", "lddt", "prob", "fident", "theader"]
    print(df_filtered[summary_cols].to_string(index=False))
EOF

echo "Post-processing done at: $(date)"
