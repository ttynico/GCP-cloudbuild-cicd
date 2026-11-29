#!/usr/bin/env bash
# After teardown: confirm nothing billable is left in any project.
export CLOUDSDK_CORE_DISABLE_PROMPTS=1
for P in $(gcloud projects list --format="value(projectId)"); do
  echo "===== $P ====="
  gcloud run services list --project="$P" 2>/dev/null
  gcloud artifacts repositories list --project="$P" 2>/dev/null
  gcloud builds triggers list --region=us-central1 --project="$P" 2>/dev/null
  gcloud compute instances list --project="$P" 2>/dev/null
done
echo "Projects pending deletion:"
gcloud projects list --filter="lifecycleState:DELETE_REQUESTED" --format="value(projectId)"
