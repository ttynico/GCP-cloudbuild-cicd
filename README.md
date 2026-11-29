# CI/CD Pipeline on GCP with Cloud Build → Cloud Run

Every push to `main` automatically **tests, builds, scans, pushes and deploys** a containerized API to Cloud Run, then verifies the live service. All infrastructure is defined in Terraform and the pipeline runs under a least-privilege service account.

> Based on *Project 6 – Set up a CI/CD Pipeline with Cloud Build* from [AWS-GCP-Azure-Cloud-Projects-Workshop](https://github.com/NotHarshhaa/AWS-GCP-Azure-Cloud-Projects-Workshop), extended with IaC, a security gate and post-deploy verification.

## Architecture

```mermaid
flowchart LR
    Dev[Developer] -->|git push main| GH[GitHub repo]
    GH -->|webhook| CB[Cloud Build trigger]
    subgraph Pipeline [cloudbuild.yaml - runs as cicd-demo-builder SA]
        T[1. pytest] --> B[2. docker build]
        B --> X[3. export image]
        X --> S[4. Trivy scan<br/>fail on CRITICAL]
        S --> P[5. push]
        P --> D[6. gcloud run deploy]
        D --> K[7. smoke test]
    end
    CB --> T
    P --> AR[(Artifact Registry<br/>cleanup policy)]
    D --> CR[Cloud Run service<br/>runs as cicd-demo-runtime SA<br/>0-2 instances]
    K -->|GET /health + version check| CR
    User[User] -->|HTTPS| CR
```

## Pipeline stages

| # | Step | Purpose | Fails the build when |
|---|------|---------|----------------------|
| 1 | `unit-tests` | `pytest` on the Flask app | any test fails |
| 2 | `build` | Docker image tagged with the commit SHA | Dockerfile error |
| 3 | `export-image` | `docker save` so the image is scanned **before** it leaves the build | — |
| 4 | `vuln-scan` | Trivy security gate | a **fixable CRITICAL** CVE is found |
| 5 | `push` | Push to Artifact Registry | — |
| 6 | `deploy` | New Cloud Run revision, `APP_VERSION=$SHORT_SHA` | deploy error |
| 7 | `smoke-test` | `/health` returns ok **and** `/` reports the new SHA | the live service is wrong |

An image that fails tests or the scan is never pushed or deployed.

## Security design

- **Dedicated build identity** – the pipeline runs as `cicd-demo-builder`, not the broad default Cloud Build service account.
- **Least privilege** for the builder:
  - `artifactregistry.writer` scoped to the **one repository**
  - `run.developer` (deploy revisions, cannot change IAM)
  - `logging.logWriter`
  - `iam.serviceAccountUser` on the **runtime SA only**
- **Runtime identity with zero roles** – the container runs as `cicd-demo-runtime`, which has no project permissions.
- **Shift-left scanning** – Trivy blocks fixable CRITICAL vulnerabilities before the push.
- **Hardened container** – `python:3.12-slim`, non-root user (UID 10001), no dev dependencies in the image.
- **Immutable, traceable releases** – each image is tagged with the Git commit SHA, and the running version is exposed at `/`.
- **Separation of concerns** – Terraform owns the service configuration; the pipeline only changes the image (`ignore_changes`).

## Cost controls

| Control | Effect |
|---------|--------|
| Cloud Run `min_instance_count = 0` | no cost when idle |
| Cloud Run `max_instance_count = 2` | caps runaway scaling |
| Artifact Registry cleanup policy | keeps the last 5 images, deletes the rest after 7 days |
| Dedicated project | the whole lab is removed with one `gcloud projects delete` |
| Billing budget | $10/month alert at 50 / 90 / 100 % |

The lab fits in the Cloud Build, Cloud Run and Artifact Registry free tiers.

## Repository layout

```
app/                 Flask API, tests, Dockerfile
cloudbuild.yaml      Pipeline definition
terraform/           APIs, Artifact Registry, service accounts + IAM, Cloud Run, trigger
scripts/             bootstrap-project.sh, manual-build.sh, check-leftovers.sh
docs/screenshots/    Evidence
```

## Deploy

Prerequisites: `gcloud`, `terraform` >= 1.6 (both preinstalled in Cloud Shell), a billing account.

```bash
# 1. Dedicated project
./scripts/bootstrap-project.sh ttyn-cicd-cloudbuild-XXXX <BILLING_ACCOUNT_ID>

# 2. Infrastructure (phase 1 - no trigger yet)
cd terraform
cp terraform.tfvars.example terraform.tfvars   # set project_id
terraform init && terraform apply
```

**3. Link GitHub (one-time, console):** Cloud Build → Repositories → *2nd gen* → Create host connection (GitHub, region `us-central1`, name `github`) → Link repository. Copy the repository resource ID.

```bash
# 4. Phase 2 - create the trigger
# set cloudbuild_repository_id in terraform.tfvars
terraform apply

# 5. Release = git push
git commit --allow-empty -m "trigger pipeline" && git push
```

## Verification

_Results and screenshots are added after the run._

## Teardown

```bash
cd terraform && terraform destroy
gcloud projects delete ttyn-cicd-cloudbuild-XXXX
./scripts/check-leftovers.sh
```
