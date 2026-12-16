# Structural Annotation Pipeline

An automated HPC pipeline for characterising protein sequences with no known function. Sequences that eggNOG-mapper can already annotate are filtered out, 3D structures are predicted for the remaining sequences with ColabFold, and the resulting structures are searched against structural databases with Foldseek to identify distant homologues and potential functions.

Developed on CSC Puhti and Mahti supercomputing environments as part of a Master's thesis project.

**Current status**
- Steps 00–05 run as a single automated SLURM job chain (`run_pipeline.sh`), including the Foldseek search and the re-annotation of Foldseek hits with eggNOG-mapper

**Requirements:** SLURM-based HPC (developed on CSC Puhti), seqkit, Python with pandas, eggNOG-mapper 2, ColabFold, MMseqs2, Foldseek and their databases. Database paths and the project account are set at the top of each script.

## Files

**run_pipeline.sh**
- Runs the whole pipeline. Submits each step as a chained SLURM job.
- Input has to be in a form of one fasta-file with ".fasta" extension.

**00_preprocess_and_number.sh**
- Does soft reprocessing for sequences by deleting possible line wrappings and "*" endings, then numbers the N resulting sequences from 1 to N (`00_numbering_seqs.py`)

**01_eggnog_mapper.sh**
- Annotates all sequences with eggNOG-mapper

**01_filter_post_eggnog.py**
- Filters out the sequences that eggNOG-mapper could annotate, and sequences longer than 1000 amino acids
- Writes the remaining sequences to a new FASTA file for structure prediction

**02_CF_MSA_step.sh**
- Creates multiple sequence alignments (MSAs) with ColabFold, which are needed to guide structure prediction
- Copies ColabFold databases to node-local NVMe storage (`$LOCAL_SCRATCH`) before execution to improve I/O performance.

**03_CF_AF2_step.sh**
- Predicts 3D structures with ColabFold (AlphaFold2) on GPU

**03_filter_post_CF.py**
- Keeps only confidently predicted structures (mean pLDDT ≥ 70) and writes a summary of passed and dropped proteins

**04_foldseek_search.sh**
- Searches the predicted structures against five structure databases with Foldseek (GPU-accelerated prefilter + TM-align)

**04_filter_and_add_FSid.py**
- Keeps hits that are structurally similar to the query protein (qTM-score ≥ 0.5) but have low sequence identity (fident ≤ 40 %)
- Assigns each surviving hit an `FS_id` and writes it into the FASTA header (`query_FSidN|...`) for the next step

**05_run_eggnog_for_FS_outputs.sh**
- Annotates the Foldseek hits with eggNOG-mapper to find possible functions for the query proteins
- The `FS_id` and Foldseek metrics (db, qtm, lddt, prob, fident) end up embedded in the `#query` column of the final `.emapper.annotations` output, since eggNOG-mapper carries the FASTA header straight through — not as separate columns


The ".sh" files with the same name as a ".py" file are wrappers that run the Python script as a SLURM job.
