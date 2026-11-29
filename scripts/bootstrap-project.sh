#!/usr/bin/env bash
# Create a dedicated, disposable GCP project for this lab and link billing.
# Usage: ./scripts/bootstrap-project.sh <project-id> <billing-account-id>
set -euo pipefail

PROJECT_ID="${1:?project id required (e.g. ttyn-cicd-cloudbuild-1234)}"
BILLING_ID="${2:?billing account id required (gcloud billing accounts list)}"

gcloud projects create "$PROJECT_ID" --name="CICD Cloud Build lab"
gcloud billing projects link "$PROJECT_ID" --billing-account="$BILLING_ID"
gcloud config set project "$PROJECT_ID"

# Needed before Terraform can manage the other APIs
gcloud services enable serviceusage.googleapis.com cloudresourcemanager.googleapis.com

echo "Project $PROJECT_ID ready. Next: cd terraform && terraform init && terraform apply"
