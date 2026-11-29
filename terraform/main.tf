locals {
  apis = [
    "artifactregistry.googleapis.com",
    "cloudbuild.googleapis.com",
    "run.googleapis.com",
    "iam.googleapis.com",
    "secretmanager.googleapis.com", # used by Cloud Build GitHub connections
  ]
  image_base = "${var.region}-docker.pkg.dev/${var.project_id}/${var.repo_name}/${var.service_name}"
}

resource "google_project_service" "apis" {
  for_each           = toset(local.apis)
  service            = each.value
  disable_on_destroy = false
}

# Docker registry with a cleanup policy so old images don't accumulate cost
resource "google_artifact_registry_repository" "app" {
  repository_id          = var.repo_name
  location               = var.region
  format                 = "DOCKER"
  description            = "Images built by Cloud Build"
  cleanup_policy_dry_run = false

  cleanup_policies {
    id     = "keep-last-5"
    action = "KEEP"
    most_recent_versions {
      keep_count = 5
    }
  }

  cleanup_policies {
    id     = "delete-older-than-7d"
    action = "DELETE"
    condition {
      older_than = "604800s"
    }
  }

  depends_on = [google_project_service.apis]
}
