output "service_url" {
  value = google_cloud_run_v2_service.app.uri
}

output "image_base" {
  value = local.image_base
}

output "builder_service_account" {
  value = google_service_account.builder.email
}

output "trigger_created" {
  value = length(google_cloudbuild_trigger.main) > 0
}
