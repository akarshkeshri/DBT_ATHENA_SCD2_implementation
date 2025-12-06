#!/usr/bin/env bash

# === CONFIG ===
PROJECT_DIR="C:\Users\AKARSH\Downloads\dbt_athen_iceberg\dbtathenadev"   #  change this
DBT_TARGET="dev"                          # from your profiles.yml (dbtathenadev -> target: dev)
LOG_DIR="$PROJECT_DIR/logs"
TIMESTAMP=$(date "+%Y-%m-%d_%H-%M-%S")
LOG_FILE="$LOG_DIR/snapshot_$TIMESTAMP.log"

# === SETUP ===
mkdir -p "$LOG_DIR"
cd "$PROJECT_DIR" || exit 1

# If you use virtualenv / conda, activate it here:
# source /path/to/venv/bin/activate

# Optional: export AWS profile or keys if you don’t use ~/.aws/credentials
# export AWS_ACCESS_KEY_ID=xxxx
# export AWS_SECRET_ACCESS_KEY=xxxx
# export AWS_DEFAULT_REGION=ap-south-1

# === RUN DBT SNAPSHOT ===
echo "[$(date)] Starting dbt snapshot..." | tee -a "$LOG_FILE"

dbt snapshot --target "$DBT_TARGET" 2>&1 | tee -a "$LOG_FILE"

echo "[$(date)] Finished dbt snapshot." | tee -a "$LOG_FILE"



