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

Prerequisites: `gcloud`, `terraform` >= 1.6, a billing account. Cloud Shell works (gcloud is preinstalled; install Terraform from the HashiCorp apt repo).

```bash
# 1. Dedicated project
./scripts/bootstrap-project.sh ttyn-cicd-cloudbuild-XXXX <BILLING_ACCOUNT_ID>

# 2. Infrastructure (phase 1 - no trigger yet)
cd terraform
cp terraform.tfvars.example terraform.tfvars   # set project_id
terraform init && terraform apply
```

**3. Link GitHub (one-time, console):** Cloud Build → Repositories → *2nd gen* → Create host connection (GitHub, region `us-central1`, name `github`). Install the Cloud Build GitHub App on **this repository only**, then *Link repository*.

```bash
# 4. Phase 2 - create the trigger (the trigger needs the FULL repository resource name)
PROJECT_ID=$(gcloud config get-value project)
REPO=$(gcloud builds repositories list --connection=github --region=us-central1 --format="value(name)")
echo "cloudbuild_repository_id = \"projects/$PROJECT_ID/locations/us-central1/connections/github/repositories/$REPO\"" >> terraform.tfvars
terraform apply

# 5. Release = git push
git commit --allow-empty -m "trigger pipeline" && git push
```

## Verification

Live run on a dedicated project (`ttyn-cicd-cloudbuild-3624`, us-central1) - 29 Nov 2026.

### 1. Happy path - push to main ships to production

| Check | Result |
|-------|--------|
| Trigger fired on `git push` (commit `f1776b3`) | build `ce83d6ad` started automatically |
| 7 pipeline steps | all green - **1 min 16 s** end to end |
| Trivy scan (Debian 13.8 base + all Python packages) | **0 vulnerabilities**, 0 secrets |
| Image in Artifact Registry | tagged `f1776b3`, 44.3 MB |
| Cloud Run revision `00002` | 100 % traffic, *deployed by `cicd-demo-builder@...`* (least-privilege SA) |
| Live endpoint `/` | `{"version": "f1776b3", ...}` |

### 2. Quality gate - a bug never reaches production

A regression was pushed on purpose (`/health` returning `degraded` instead of `ok`):

| Commit | Build | Result |
|--------|-------|--------|
| `f1776b3` - initial release | `ce83d6ad` | SUCCESS - deployed |
| `3b3443a` - intentional bug | `08614351` | **FAILURE in 27 s** at `unit-tests` (`1 failed, 2 passed`); build, scan, push and deploy **skipped** |
| `9878124` - `git revert` | `2a425ab1` | SUCCESS - fixed version deployed |

While the broken commit was on `main`, production kept serving `{"status": "ok"}` from the previous revision.

### Screenshots

| # | Evidence |
|---|----------|
| 00 | ![Before](docs/screenshots/00-before-placeholder.png) Placeholder revision created by Terraform, before the first pipeline run |
| 01 | ![History](docs/screenshots/01-build-history.png) Build triggered by the push of `f1776b3` |
| 02 | ![Steps](docs/screenshots/02-build-steps.png) The 7 pipeline steps, all green |
| 03a | ![Trivy](docs/screenshots/03a-trivy-report.png) Trivy report - OS and Python packages |
| 03b | ![Trivy clean](docs/screenshots/03b-trivy-clean.png) 0 = clean, no security findings |
| 04 | ![Registry](docs/screenshots/04-artifact-registry.png) Image tagged with the commit SHA |
| 05a | ![Revision](docs/screenshots/05a-cloud-run-revision.png) New revision deployed by the builder service account, max 2 instances |
| 05b | ![Env](docs/screenshots/05b-cloud-run-env.png) `APP_VERSION=f1776b3` injected by the pipeline |
| 06 | ![Live](docs/screenshots/06-live-version.png) Live endpoint reporting the deployed version |
| 07a | ![Trigger](docs/screenshots/07a-trigger-list.png) Push-to-branch trigger |
| 07b | ![Trigger config](docs/screenshots/07b-trigger-config.png) Trigger configuration |
| 08a | ![Failed](docs/screenshots/08a-failed-unit-tests.png) Intentional bug caught by unit tests - later steps skipped |
| 08b | ![Prod OK](docs/screenshots/08b-prod-unaffected.png) Production unaffected while the bug was on `main` |
| 08c | ![Cycle](docs/screenshots/08c-history-green-red-green.png) Green → red → green: release, blocked bug, revert |

## Troubleshooting log

| Issue | Cause | Fix |
|-------|-------|-----|
| `./scripts/*.sh: Permission denied` in Cloud Shell | executable bit lost when committing from Windows | `git update-index --chmod=+x scripts/*.sh` |
| `terraform` prints install instructions in Cloud Shell | Terraform is no longer preinstalled; a shim shadows the binary | install from the HashiCorp apt repo, then `alias terraform=/usr/bin/terraform` |
| `connection refused` while enabling an API | transient network error | re-run `terraform apply` (idempotent) |
| Trigger: `repository ... is malformed` | `gcloud builds repositories list` returns the short name | pass the full `projects/.../connections/github/repositories/...` name |

## Teardown

```bash
cd terraform && terraform destroy
gcloud projects delete ttyn-cicd-cloudbuild-XXXX
./scripts/check-leftovers.sh
```
