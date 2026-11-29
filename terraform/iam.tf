# Identity the Cloud Run service runs as - no project roles at all
resource "google_service_account" "runtime" {
  account_id   = "cicd-demo-runtime"
  display_name = "Cloud Run runtime (no permissions)"
  depends_on   = [google_project_service.apis]
}

# Identity the Cloud Build pipeline runs as (instead of the broad default SA)
resource "google_service_account" "builder" {
  account_id   = "cicd-demo-builder"
  display_name = "Cloud Build pipeline (least privilege)"
  depends_on   = [google_project_service.apis]
}

# Push images - scoped to the single repository
resource "google_artifact_registry_repository_iam_member" "builder_push" {
  location   = google_artifact_registry_repository.app.location
  repository = google_artifact_registry_repository.app.name
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${google_service_account.builder.email}"
}

# Deploy new Cloud Run revisions (no permission to change IAM)
resource "google_project_iam_member" "builder_run" {
  project = var.project_id
  role    = "roles/run.developer"
  member  = "serviceAccount:${google_service_account.builder.email}"
}

# Write build logs
resource "google_project_iam_member" "builder_logs" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.builder.email}"
}

# Allow the builder to deploy revisions that run as the runtime SA - only that SA
resource "google_service_account_iam_member" "builder_act_as_runtime" {
  service_account_id = google_service_account.runtime.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${google_service_account.builder.email}"
}
