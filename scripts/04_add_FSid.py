import sys
import os
import pandas as pd

if len(sys.argv) < 2:
    sys.exit(f"Usage: {sys.argv[0]} RUN_ID")

run_id = sys.argv[1]

output_dir = f"../results/{run_id}/04_foldseek"
input_path = os.path.join(output_dir, "all_hits_global.tsv")
fasta_path = os.path.join(output_dir, "all_hits_global_with_FSid.fasta")
tsv_out_path = os.path.join(output_dir, "all_hits_global_with_FSid.tsv")

df = pd.read_csv(input_path, sep="\t")

# add running FS_id number
df["FS_id"] = range(1, len(df) + 1)

# --- Write FASTA file ---
with open(fasta_path, "w") as f:
    for _, row in df.iterrows():
        header = f">{row['query']}_FSid{row['FS_id']}"
        seq = row["tseq"]
        f.write(f"{header}\n{seq}\n")

# --- Save updated TSV with FS_id ---
df.to_csv(tsv_out_path, sep="\t", index=False)

print(f"Done. {len(df)} rows -> FS_id 1 to {len(df)}")
print(f"FASTA written to: {fasta_path}")
print(f"TSV written to: {tsv_out_path}")
