#!/bin/bash
#SBATCH --job-name=00_preprocess_and_number
#SBATCH --account=project_2014323
#SBATCH --partition=small
#SBATCH --time=00:10:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=8000
#SBATCH --output=../logs/00_preprocess_and_number_%j.out
#SBATCH --error=../logs/00_preprocess_and_number_%j.err

module load bio-apps/v202603
module load seqkit/2.13.0

#how many seq
files=(../data/raw/*.fasta)

if [ ! -e "${files[0]}" ]; then
    echo "Error: No .fasta file found in ../data/raw/"
    exit 1
fi

if [ "${#files[@]}" -gt 1 ]; then
    echo "Error: Multiple .fasta files found, please specify one:"
    printf '  %s\n' "${files[@]}"
    exit 1
fi

INPUT_FILE="${files[0]}"
STEM=$(basename "${INPUT_FILE}" .fasta)
PROCESSED="../results/${RUN_ID}/00_processed_fasta/${RUN_ID}_processed.fasta"
mkdir -p "../results/${RUN_ID}/00_processed_fasta"

#delete if ends with * and remove line wrappings
sed 's/\*$//' ${INPUT_FILE} | seqkit seq -w 0 > "${PROCESSED}"

#you can print stats for inputfile for user:
seqkit stats ${INPUT_FILE}


# Run the numbering python file
echo -e "\n ---- numbering sequences ---- "
module load python-data/3.12-31.03
python3 00_numbering_seqs.py "$RUN_ID"
