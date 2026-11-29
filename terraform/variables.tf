variable "project_id" {
  description = "Dedicated GCP project for this lab (deleted at the end)"
  type        = string
}

variable "region" {
  description = "Region for Artifact Registry, Cloud Run and Cloud Build"
  type        = string
  default     = "us-central1"
}

variable "service_name" {
  description = "Cloud Run service name (must match _SERVICE in cloudbuild.yaml)"
  type        = string
  default     = "cloudbuild-cicd-demo"
}

variable "repo_name" {
  description = "Artifact Registry repository (must match _REPO in cloudbuild.yaml)"
  type        = string
  default     = "app-images"
}

variable "cloudbuild_repository_id" {
  description = <<-EOT
    Full ID of the GitHub repository linked in Cloud Build (2nd gen), e.g.
    projects/PROJECT/locations/us-central1/connections/github/repositories/OWNER-REPO.
    Leave empty on the first apply; the trigger is created on the second apply.
  EOT
  type        = string
  default     = ""
}

variable "branch_regex" {
  description = "Branch that triggers the pipeline"
  type        = string
  default     = "^main$"
}
