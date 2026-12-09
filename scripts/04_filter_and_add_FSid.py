import sys
import os
import pandas as pd

if len(sys.argv) < 2:
    sys.exit(f"Usage: {sys.argv[0]} RUN_ID")

run_id = sys.argv[1]

output_dir = f"../results/{run_id}/04_foldseek"
dbs = ["afdb50", "afdb_swissprot", "esmatlas30", "pdb", "bfvd"]

METRICS_COLS = [
    "query", "target", "prob", "alntmscore", "qtmscore",
    "ttmscore", "lddt", "fident", "alnlen", "evalue",
    "bits", "qcov", "tcov"
]
SEQ_COLS = ["query", "theader", "tseq"]


# ================================
# COMBINE: read per-DB result/hit TSVs into one raw table
# ================================
raw_tables = []

for db in dbs:
    metrics_file = os.path.join(output_dir, f"results_{db}_{run_id}.tsv")
    seq_file = os.path.join(output_dir, f"hits_{db}.tsv")

    if not os.path.exists(metrics_file) or not os.path.exists(seq_file):
        print(f"[WARN] Missing files for {db}, skipping")
        continue

    df_metrics = pd.read_csv(metrics_file, sep="\t", names=METRICS_COLS, skiprows=1)
    df_seq = pd.read_csv(seq_file, sep="\t", names=SEQ_COLS)

    df_combined = df_metrics.join(df_seq[["theader", "tseq"]])
    df_combined["source_db"] = db

    print(f"[{db}] hits loaded: {len(df_combined)}")
    raw_tables.append(df_combined)

df_all_raw = pd.concat(raw_tables, ignore_index=True)
raw_tsv = os.path.join(output_dir, "all_hits_raw.tsv")
df_all_raw.to_csv(raw_tsv, sep="\t", index=False)
print(f"Raw combined hits saved -> {raw_tsv}  ({len(df_all_raw)} hits)")

# ================================
# FILTER: qtmscore + fident, global across all DBs
# ================================
df_filtered = df_all_raw[
    (df_all_raw["qtmscore"] >= 0.5) &
    (df_all_raw["fident"] <= 0.4)
].copy()

print(f"Hits after filtering: {len(df_filtered)}")

if df_filtered.empty:
    sys.exit("No hits passed filters.")

df_filtered = df_filtered.sort_values(
    ["query", "qtmscore", "lddt"], ascending=[True, False, False]
).reset_index(drop=True)

filtered_tsv = os.path.join(output_dir, "all_hits_global.tsv")
df_filtered.to_csv(filtered_tsv, sep="\t", index=False)
print(f"Filtered hits saved -> {filtered_tsv}  ({len(df_filtered)} hits)")

# ================================
# ADD FS_id + write final TSV/FASTA
# ================================
df_filtered["FS_id"] = range(1, len(df_filtered) + 1)

fasta_path = os.path.join(output_dir, "all_hits_global_with_FSid.fasta")
with open(fasta_path, "w") as fa:
    for _, row in df_filtered.iterrows():
        if pd.notna(row.get("tseq")) and str(row["tseq"]).strip():
            header = (
                f">{row['query']}_FSid{row['FS_id']}"
                f"|{row.get('theader', 'no_header')}"
                f"|db={row['source_db']}"
                f"|qtm={row['qtmscore']:.3f}"
                f"|lddt={row['lddt']:.3f}"
                f"|prob={row['prob']:.3f}"
                f"|fident={row['fident']:.3f}"
            )
            fa.write(header + "\n")
            fa.write(str(row["tseq"]).strip() + "\n")

tsv_out_path = os.path.join(output_dir, "all_hits_global_with_FSid.tsv")
df_filtered.to_csv(tsv_out_path, sep="\t", index=False)

print(f"FASTA written to: {fasta_path}  ({len(df_filtered)} entries)")
print(f"TSV written to: {tsv_out_path}")

print("\n===== SUMMARY: all hits =====")
summary_cols = ["query", "source_db", "qtmscore", "lddt", "prob", "fident", "theader", "FS_id"]
print(df_filtered[summary_cols].to_string(index=False))
