# Wisecow Application – Docker, Kubernetes, CI/CD & Monitoring

> **Accuknox DevOps Trainee Practical Assessment**  
> Problem Statement 1: Containerisation and Deployment of Wisecow on Kubernetes  
> Problem Statement 2: Automated Backup Solution and Application Health Checker

---

## 1. Project Overview

This project containerises the [Wisecow application](https://github.com/nyrahul/wisecow), deploys it on **Google Kubernetes Engine (GKE) Autopilot**, publishes the Docker image to **GitHub Container Registry (GHCR)**, and automates build and deployment through **GitHub Actions**.

The application is exposed through a Kubernetes Service and Ingress and is available over HTTPS at:

**Application URL:** https://wisecow.diis.tech/

The project also includes two Bash utilities for the second assessment problem:

1. **Automated Backup Solution** – transfers a selected directory to a remote Linux server using SSH and `rsync`.
2. **Application Health Checker** – checks the application’s HTTP response, reports UP/DOWN, measures response time, and writes a timestamped log.

### Project details

| Item | Value |
|---|---|
| Application | Wisecow |
| Source repository | https://github.com/nyrahul/wisecow |
| Deployment platform | Google Kubernetes Engine (GKE) Autopilot |
| GCP project | `agent-ai-516616` |
| GKE cluster | `wisecow-gke` |
| GKE region | `asia-south1` |
| Kubernetes namespace | `wisecow` |
| Application/container port | `4499` |
| Container registry | GitHub Container Registry (GHCR) |
| Image | `ghcr.io/jatavkapil123/wisecow` |
| Domain | `wisecow.diis.tech` |
| Public endpoint | https://wisecow.diis.tech/ |

---

## 2. Architecture

```mermaid
flowchart TD
    A[Developer pushes code to GitHub main] --> B[GitHub Actions]
    B --> C[Validate wisecow.sh]
    C --> D[Build Docker image]
    D --> E[Push image to GHCR]
    E --> F[Authenticate to Google Cloud]
    F --> G[Connect to GKE Autopilot]
    G --> H[Apply Kubernetes manifests]
    H --> I[Update Deployment image using commit SHA]
    I --> J[Wait for rollout]
    J --> K[Wisecow Pods]
    K --> L[Kubernetes Service :4499]
    L --> M[Ingress]
    M --> N[wisecow.diis.tech over HTTPS]

    O[Google Cloud Monitoring] --> P[GKE cluster and workload metrics]
    Q[Application Health Checker] --> R[HTTP status and response-time log]
    R --> N
```

### Main components

- **GitHub:** Source-code repository and workflow trigger.
- **GitHub Actions:** Builds and pushes the image, then deploys it to GKE.
- **Docker:** Packages the application and its required Linux dependencies.
- **GHCR:** Stores versioned container images.
- **GKE Autopilot:** Runs and manages the Kubernetes workloads.
- **Kubernetes Deployment:** Maintains the desired number of application replicas.
- **Kubernetes Service:** Provides a stable in-cluster endpoint on port `4499`.
- **Ingress:** Routes external HTTP/HTTPS traffic to the Service.
- **TLS:** Secures browser-to-application traffic for the configured domain.
- **Cloud Monitoring and Logging:** Provide GKE infrastructure/workload observability.
- **Bash scripts:** Provide application health checking and remote backup functionality.

---

## 3. Repository Structure

The project repository is organised as follows:

```text
wisecow/
├── .github/
│   └── workflows/
│       └── ci-cd.yaml
│
├── kubernetes/
│   ├── namespace.yaml
│   ├── deployment.yaml
│   ├── service.yaml
│   ├── ingress.yaml
│   ├── cluster-issuer.yaml       # If retained in the repository
│   └── certificate.yaml          # If retained in the repository
│
├── scripts/
│   ├── automated_backup.sh
│   └── app_health_check.sh
│
├── logs/                          # Runtime logs; do not commit log files
│
├── Dockerfile
├── wisecow.sh
├── .gitignore
└── README.md
```

> Keep the actual repository structure aligned with this tree. If a manifest or file is not present in your repository, remove that entry from this documentation.

---

## 4. Dockerisation

### Dockerfile

The Docker image uses Ubuntu 24.04 and installs the packages needed by the Wisecow shell application.

```dockerfile
FROM ubuntu:24.04

WORKDIR /app

RUN apt-get update && apt-get install -y \
    bash \
    cowsay \
    fortune-mod \
    fortunes-min \
    netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*

ENV PATH="/usr/games:${PATH}"

COPY . .

RUN chmod +x *.sh

EXPOSE 4499

CMD ["bash", "wisecow.sh"]
```

### Build the image locally

```bash
docker build -t wisecow:local .
```

### Run the container locally

```bash
docker run --rm -p 4499:4499 wisecow:local
```

Test the application:

```bash
curl -i http://localhost:4499/
```

The application is expected to return an HTTP response and Wisecow output.

---

## 5. Container Registry – GitHub Container Registry

The project uses GHCR to store Docker images.

**Image repository:**

```text
ghcr.io/jatavkapil123/wisecow
```

The GitHub Actions workflow authenticates to GHCR using the automatically provided `GITHUB_TOKEN` and the workflow's `packages: write` permission.

Two tags are published:

- `latest` – convenient tag for the latest successful build.
- `<Git commit SHA>` – immutable deployment reference for a specific source revision.

Using a commit-SHA tag makes it possible to identify which source revision is deployed.

---

## 6. Kubernetes Deployment on GKE Autopilot

### Cluster configuration

| Setting | Configuration |
|---|---|
| Platform | Google Kubernetes Engine |
| Mode | Autopilot |
| Cluster | `wisecow-gke` |
| Region | `asia-south1` |
| Namespace | `wisecow` |

### Namespace

The namespace separates the Wisecow application resources from resources in other namespaces.

```bash
kubectl apply -f kubernetes/namespace.yaml
```

### Deployment

The Kubernetes Deployment runs the Wisecow container. The configured deployment uses two replicas and exposes container port `4499`.

```bash
kubectl apply -f kubernetes/deployment.yaml
```

Check the Deployment and Pods:

```bash
kubectl get deployment -n wisecow
kubectl get pods -n wisecow
kubectl rollout status deployment/wisecow -n wisecow
```

### Service

The Kubernetes Service exposes the application internally on port `4499` and provides a stable endpoint for the Ingress.

```bash
kubectl apply -f kubernetes/service.yaml
kubectl get svc -n wisecow
```

The in-cluster application endpoint used by other Pods is:

```text
http://wisecow-service.wisecow.svc.cluster.local:4499/
```

### Ingress and domain

The Ingress routes requests for `wisecow.diis.tech` to the `wisecow-service` Service on port `4499`.

```bash
kubectl apply -f kubernetes/ingress.yaml
kubectl get ingress -n wisecow
```

The domain's DNS configuration must point to the Ingress IP shown by:

```bash
kubectl get ingress -n wisecow
```

Do not change the existing working Ingress address, hostname, or TLS secret without checking the current cluster configuration first.

---

## 7. TLS / HTTPS

The application is publicly accessed using:

**https://wisecow.diis.tech/**

The Kubernetes Ingress is configured to use the TLS secret:

```text
wisecow-tls
```

The project used cert-manager and an ACME ClusterIssuer configuration during TLS setup. The certificate resource and issuer configuration are kept separate from the routine application deployment workflow so that an ordinary application image update does not repeatedly reinstall cert-manager or recreate certificate infrastructure.

### Verify HTTPS

```bash
curl -I https://wisecow.diis.tech/
```

Check the certificate presented by the endpoint:

```bash
echo | openssl s_client \
  -servername wisecow.diis.tech \
  -connect wisecow.diis.tech:443 2>/dev/null \
  | openssl x509 -noout -subject -issuer -dates
```

Check Kubernetes certificate resources, if cert-manager is managing the certificate:

```bash
kubectl get certificate -n wisecow
kubectl describe certificate wisecow-certificate -n wisecow
kubectl get secret wisecow-tls -n wisecow
```

> A successful HTTPS page load confirms that the endpoint is reachable over HTTPS. The certificate's issuer, validity dates, renewal status, and Kubernetes Certificate Ready condition should still be checked independently.

---

## 8. CI/CD – GitHub Actions

Workflow file:

```text
.github/workflows/ci-cd.yaml
```

### Trigger

The workflow runs when code is pushed to the `main` branch. It can also be started manually using `workflow_dispatch`.

### Pipeline stages

1. **Checkout:** Retrieves the repository source code.
2. **Shell validation:** Runs `bash -n wisecow.sh` to check shell syntax.
3. **GHCR login:** Authenticates using `GITHUB_TOKEN`.
4. **Docker Buildx setup:** Prepares the Docker build environment.
5. **Build and push:** Builds the image and pushes `latest` and commit-SHA tags to GHCR.
6. **Google Cloud authentication:** Authenticates using Workload Identity Federation.
7. **GKE credentials:** Retrieves credentials for the `wisecow-gke` cluster.
8. **Apply manifests:** Applies the namespace, Service, Deployment, and Ingress manifests.
9. **Update image:** Updates the `wisecow` Deployment to the image tagged with the current Git commit SHA.
10. **Rollout verification:** Waits for Kubernetes to complete the rollout.
11. **HTTPS verification:** Checks the public application endpoint with `curl`.

### CI/CD flow

```text
Git push to main
       |
       v
GitHub Actions starts
       |
       v
Validate shell script
       |
       v
Build Docker image
       |
       v
Push image to GHCR
       |
       v
Authenticate to Google Cloud
       |
       v
Connect to GKE
       |
       v
Apply Kubernetes manifests
       |
       v
Update Deployment image
       |
       v
Wait for rollout
       |
       v
Check HTTPS endpoint
       |
       v
Deployment workflow completes
```

### Required GitHub Actions secrets

Configure these under:

**GitHub repository → Settings → Secrets and variables → Actions**

| Secret | Purpose |
|---|---|
| `WIF_PROVIDER` | Full Workload Identity Provider resource name |
| `GKE_SERVICE_ACCOUNT` | Google Cloud service-account email used by the workflow |

The Google Cloud service account must have the required permissions for Workload Identity Federation, GKE access, and Kubernetes deployment operations.

### Verify the deployment

```bash
kubectl rollout status deployment/wisecow -n wisecow
kubectl get pods -n wisecow
kubectl get svc -n wisecow
kubectl get ingress -n wisecow
curl -I https://wisecow.diis.tech/
```

### TLS handling in routine CI/CD

The normal application deployment pipeline does not reinstall cert-manager or repeatedly recreate the ClusterIssuer and Certificate. These are cluster-level TLS resources and should remain managed separately from routine application image releases.

---

## 9. Monitoring and Observability

### 9.1 GKE infrastructure monitoring

Google Cloud Monitoring can be used to observe GKE cluster and workload metrics, including:

- CPU and memory utilisation.
- Kubernetes workload and Pod health.
- Container resource utilisation.
- Cluster and workload behaviour.

Google Cloud Logging can be used to inspect available Kubernetes and container logs.

Open the GKE cluster in Google Cloud Console:

https://console.cloud.google.com/kubernetes/list?project=agent-ai-516616

Select `wisecow-gke` and open the **Observability** view.

Useful commands:

```bash
kubectl get pods -n wisecow
kubectl get deployment wisecow -n wisecow
kubectl describe deployment wisecow -n wisecow
kubectl top pods -n wisecow
kubectl get events -n wisecow --sort-by=.metadata.creationTimestamp
```

> `kubectl top pods` requires metrics to be available. Cloud Monitoring dashboards and alert policies should be checked in the Google Cloud Console. Do not claim that notifications or alert policies are configured unless they have actually been created and tested.

### 9.2 Application Health Checker

Script:

```text
scripts/app_health_check.sh
```

The script checks the configured application URL using `curl`.

Features:

- HTTP status-code check.
- Connection and total request timeout.
- UP/DOWN result.
- Response-time measurement.
- Timestamped log output.
- Non-zero exit status when the check fails.

Run the script:

```bash
chmod +x scripts/app_health_check.sh
bash scripts/app_health_check.sh
```

Use a different URL:

```bash
APP_URL=https://wisecow.diis.tech/ \
bash scripts/app_health_check.sh
```

Example successful output:

```text
UP | URL=https://wisecow.diis.tech/ | HTTP=200 | Response=0.XXXs
```

Example failure test:

```bash
APP_URL=https://invalid.example.test \
bash scripts/app_health_check.sh
```

The expected result is a `DOWN` message, usually with HTTP status `000` when the host cannot be reached.

View the log:

```bash
cat logs/app_health.log
```

The health-check script is a standalone Bash utility. It is not automatically scheduled by Kubernetes unless a CronJob or another scheduler is separately configured.

---

## 10. Problem Statement 2 – Automated Backup Solution

Script:

```text
scripts/automated_backup.sh
```

### Objective

Back up a selected local directory to a remote Linux server and report whether the operation succeeded or failed.

### Tools used

- Bash
- SSH
- rsync
- Linux `find`
- Timestamped logs

### Features

- Configurable source directory.
- Configurable remote username, host, and destination directory.
- SSH connectivity check.
- Timestamp-based backup directory.
- File transfer using `rsync`.
- Basic destination-directory verification.
- Retention cleanup for old backup directories.
- Success/failure logging.

### Prerequisites

On the source machine:

```bash
sudo apt update
sudo apt install rsync openssh-client -y
```

On the remote server, SSH access and `rsync` must be available. Configure key-based SSH authentication before running the script.

Generate a key if required:

```bash
ssh-keygen -t ed25519
```

Copy the public key to the remote account:

```bash
ssh-copy-id backupuser@REMOTE_SERVER_IP
```

Test SSH:

```bash
ssh backupuser@REMOTE_SERVER_IP
```

### Run the backup

```bash
chmod +x scripts/automated_backup.sh

SOURCE_DIR=/var/www/html \
REMOTE_USER=backupuser \
REMOTE_HOST=REMOTE_SERVER_IP \
REMOTE_DIR=/home/backupuser/backups \
RETENTION_DAYS=7 \
bash scripts/automated_backup.sh
```

Replace the example username, host, source directory, and destination with valid values for your environment.

### Backup result and logs

The script creates a timestamped remote directory similar to:

```text
/home/backupuser/backups/backup-YYYY-MM-DD_HH-MM-SS/
```

View local backup logs:

```bash
cat logs/backup.log
```

### Important operational notes

- The remote server must be reachable over SSH.
- The SSH key must have access to the destination directory.
- The source directory must exist.
- The destination should be a dedicated backup location.
- The script uses `rsync --delete` within a newly created timestamped backup directory. Do not change the destination to a shared directory containing unrelated files.
- Retention cleanup permanently deletes matching old `backup-*` directories older than the configured retention period. Confirm the remote path and retention value before enabling it on important data.
- This script performs a remote directory copy using rsync; it does not create a compressed archive or a database-consistent snapshot.

**Submission verification:** Run the script against a real remote Linux server, confirm that the timestamped destination directory contains the expected files, and check the success/failure log before describing the backup as successfully tested.

---

## 11. Problems Faced and Resolutions

The following records the main troubleshooting areas encountered during implementation. The exact cause of a failure should be confirmed from the corresponding logs before applying a fix.

### 11.1 Missing application dependencies in the container

**Problem:** The initial Ubuntu-based container did not have all the commands required by the Wisecow shell application. The application reported an error during prerequisite checks.

**Resolution:** Added the required packages to the Dockerfile:

- `cowsay`
- `fortune-mod`
- `fortunes-min`
- `netcat-openbsd`
- `bash`

Also added `/usr/games` to `PATH` so the application can find the installed game utilities.

### 11.2 GHCR package permission error

**Problem:** The image push initially returned a registry permission error.

**Resolution:** Configured the GitHub Actions workflow with `packages: write` permission and authenticated to GHCR using the workflow's `GITHUB_TOKEN`. The GHCR package access settings were also checked.

### 11.3 GKE Autopilot deployment and access

**Problem:** The application needed to be deployed to a managed Kubernetes environment rather than only run locally.

**Resolution:** Created and used the GKE Autopilot cluster `wisecow-gke` in `asia-south1`, connected to it using GKE credentials, and deployed the application into the `wisecow` namespace.

### 11.4 cert-manager Cainjector leader-election permission

**Problem:** During TLS setup, cert-manager Cainjector encountered a GKE Autopilot managed-namespace permission restriction when attempting leader election in `kube-system`.

**Resolution attempted:** A namespaced Role and RoleBinding were created in the `cert-manager` namespace, and the Cainjector leader-election namespace was adjusted. This was intended to keep leader election within an application-managed namespace.

### 11.5 ClusterIssuer readiness timeout

**Problem:** The workflow's wait for `ClusterIssuer/letsencrypt-staging` to become Ready timed out.

**Troubleshooting:** The ClusterIssuer status, cert-manager logs, webhook health, and certificate events are the relevant diagnostic sources. A `kubectl describe` command displays status and events; it does not itself configure or repair the issuer.

**Deployment design decision:** Routine application CI/CD was separated from cert-manager installation and certificate provisioning. This avoids making every application image deployment depend on repeating cluster-level TLS setup.

### 11.6 HTTPS and Ingress verification

**Problem:** DNS, Ingress provisioning, and certificate readiness needed to be checked independently.

**Resolution:** The Ingress was configured for `wisecow.diis.tech` and the TLS secret `wisecow-tls`. The public HTTPS endpoint should be checked using `curl` and `openssl` as documented above.

**Current endpoint:** https://wisecow.diis.tech/

### 11.7 Deployment verification

**Problem:** A successful image build alone does not prove that the updated image is running in Kubernetes.

**Resolution:** The workflow updates the Deployment image to the current commit-SHA tag and waits for `kubectl rollout status` before performing the HTTPS check.

---

## 12. Useful Troubleshooting Commands

### Pods

```bash
kubectl get pods -n wisecow
kubectl describe pod POD_NAME -n wisecow
kubectl logs deployment/wisecow -n wisecow
```

### Deployment

```bash
kubectl get deployment wisecow -n wisecow
kubectl rollout status deployment/wisecow -n wisecow
kubectl rollout history deployment/wisecow -n wisecow
```

### Service and Ingress

```bash
kubectl get svc -n wisecow
kubectl describe svc wisecow-service -n wisecow
kubectl get ingress -n wisecow
kubectl describe ingress wisecow-ingress -n wisecow
```

### TLS

```bash
kubectl get certificate -n wisecow
kubectl get secret wisecow-tls -n wisecow
curl -Iv https://wisecow.diis.tech/
```

### Application endpoint

```bash
curl -i https://wisecow.diis.tech/
```

---

## 13. Assessment Requirement Mapping

### Problem Statement 1 – Containerisation and Kubernetes Deployment

| Assessment requirement | Project implementation |
|---|---|
| Dockerfile | Root-level `Dockerfile` |
| Kubernetes Deployment | `kubernetes/deployment.yaml` |
| Kubernetes Service | `kubernetes/service.yaml` |
| Kubernetes manifests | `kubernetes/` directory |
| Build and push image | GitHub Actions + GHCR |
| Continuous Deployment challenge | GitHub Actions deploy job + GKE |
| TLS challenge | Ingress + `wisecow-tls` |
| Public GitHub repository | Verify repository visibility before submission |

### Problem Statement 2 – Selected objectives

| Selected objective | Implementation |
|---|---|
| Automated Backup Solution | `scripts/automated_backup.sh` using SSH and rsync |
| Application Health Checker | `scripts/app_health_check.sh` using curl |

---

## 14. Final Verification Before Submission

Run the checks below and retain screenshots or logs as evidence.

### A. Repository

- [ ] GitHub repository visibility is **Public**.
- [ ] Dockerfile is present.
- [ ] Kubernetes manifests are present.
- [ ] GitHub Actions workflow is present.
- [ ] Both Bash scripts are present.
- [ ] README matches the actual files in the repository.
- [ ] No credentials, private keys, tokens, or real secret values are committed.

### B. CI/CD

- [ ] A push to `main` triggers GitHub Actions.
- [ ] Docker image build succeeds.
- [ ] GHCR push succeeds.
- [ ] GKE authentication succeeds.
- [ ] Deployment rollout succeeds.
- [ ] HTTPS health check succeeds.

### C. Application and TLS

- [ ] `kubectl get pods -n wisecow` shows the expected healthy Pods.
- [ ] `kubectl rollout status deployment/wisecow -n wisecow` succeeds.
- [ ] `curl -I https://wisecow.diis.tech/` succeeds.
- [ ] Certificate subject, issuer, and expiry dates are checked.

### D. Problem Statement 2

- [ ] Application Health Checker returns UP for the working Wisecow URL.
- [ ] Application Health Checker returns DOWN for an unreachable test URL.
- [ ] Health-check log is generated.
- [ ] Automated backup is run against a real remote Linux server.
- [ ] Backup files are checked on the remote destination.
- [ ] Backup success/failure log is checked.

---

## 15. Conclusion

The Wisecow application has been containerised and deployed on GKE Autopilot. GitHub Actions automates the image build, GHCR push, and Kubernetes deployment flow. The application is exposed through the configured domain and HTTPS endpoint.

The project also includes Bash implementations for a remote automated backup solution and an HTTP application health checker. Before final submission, verify the backup against a real remote server, confirm the health-check success and failure cases, ensure the GitHub repository is public, and retain successful CI/CD and HTTPS verification evidence.

**Application:** https://wisecow.diis.tech/

**Container image:** `ghcr.io/jatavkapil123/wisecow`
