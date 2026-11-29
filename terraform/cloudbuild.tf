# Push-to-main trigger. Created only once the GitHub repo is linked in the console.
resource "google_cloudbuild_trigger" "main" {
  count = var.cloudbuild_repository_id == "" ? 0 : 1

  name            = "${var.service_name}-main"
  location        = var.region
  description     = "Test, build, scan, push and deploy on every push to main"
  filename        = "cloudbuild.yaml"
  service_account = google_service_account.builder.id

  repository_event_config {
    repository = var.cloudbuild_repository_id
    push {
      branch = var.branch_regex
    }
  }

  substitutions = {
    _REGION  = var.region
    _REPO    = var.repo_name
    _SERVICE = var.service_name
  }

  depends_on = [
    google_project_iam_member.builder_run,
    google_project_iam_member.builder_logs,
    google_artifact_registry_repository_iam_member.builder_push,
    google_service_account_iam_member.builder_act_as_runtime,
  ]
}
