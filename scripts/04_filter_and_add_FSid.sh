#!/bin/bash
#SBATCH --job-name=04_filter_and_add_FSid
#SBATCH --account=project_2014323
#SBATCH --partition=small
#SBATCH --time=00:20:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=16000
#SBATCH --output=../logs/04_filter_and_add_FSid_%j.out
#SBATCH --error=../logs/04_filter_and_add_FSid_%j.err


#===== DEBUGGING HARDCODE ====
RUN_ID=gradu_data_1500_sample_20261201_140953
#============================

module load python-data/3.12-31.03
python3 04_filter_and_add_FSid.py "$RUN_ID"
