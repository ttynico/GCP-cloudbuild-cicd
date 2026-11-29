#!/usr/bin/env bash
# Run the pipeline once without the GitHub trigger (useful for debugging).
set -euo pipefail
cd "$(dirname "$0")/.."

PROJECT_ID="$(gcloud config get-value project)"
SA="cicd-demo-builder@${PROJECT_ID}.iam.gserviceaccount.com"

gcloud builds submit . \
  --config=cloudbuild.yaml \
  --region=us-central1 \
  --service-account="projects/${PROJECT_ID}/serviceAccounts/${SA}" \
  --substitutions=SHORT_SHA="manual$(date +%H%M%S)"
