#!/bin/bash

# Interactive cancellation of Slurm jobs

# Requires AWK and fzf

set -e

print_usage() {
  printf "usage: %s [-f <format>] [-s <height>]\n" "${0##*/}" > /dev/stderr
}

# Default args
format="%10i %9P %12j %2t %10M %6D %N"
height="25%"

# Parse args
while getopts "f:s:h" opt; do
  case "$opt" in
    f)
      format="$OPTARG"
      ;;
    s)
      height="$OPTARG"
      ;;
    h | *)
      print_usage
      exit 1
      ;;
  esac
done

# Get the list of running jobs for the current user
output=$(squeue -u $USER --format="$format")
header=$(head -n 1 <<< $output)
jobs=$(tail -n +2 <<< $output)

# Get job ID index
index=1
found=0
for field in $header; do
  if [ $field = "JOBID" ]; then
    found=1
    break
  fi
  ((index++))
done
if [ $found -ne 1 ]; then
  echo "Failed to find JOBID field in header."
  exit 1
fi

# Check if there are any jobs to cancel
if [ -z "$jobs" ]; then
  echo "No running jobs found."
  exit 1
fi

# Use fzf to select multiple jobs to cancel
header+=$'\n\nHighlight job and press enter to cancel (select/deselect: tab/shift-tab, abort: ^C)'
selected_jobs=$(fzf --header="${header}" --multi --height="$height" <<< $jobs)

# Check if any jobs were selected
if [ -z "$selected_jobs" ]; then
  echo "No jobs selected."
  exit 1
fi

# Extract the job IDs from the selected jobs
program='{print $'$index'}'
job_ids=$(echo "$selected_jobs" | awk "$program")

# Cancel the selected jobs
for job_id in $job_ids; do
  scancel "$job_id"

  # Confirm cancellation
  if [ $? -eq 0 ]; then
    echo "Job $job_id has been cancelled."
  else
    echo "Failed to cancel job $job_id."
  fi
done
