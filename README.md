# Facility Fault Log

A small service for reporting equipment faults in health facilities, built for the
Savannah Informatics DevOps take-home assessment. It holds no patient data.

> AI assistance: see [docs/AI_REFLECTION.md](docs/AI_REFLECTION.md).

## Architecture

```
GitHub Actions --OIDC--> AWS role --> S3 (release bundle)
                                  \-> SSM Run Command --> EC2 (Ubuntu 24.04, static IP)
Internet --:80--> Nginx --> 127.0.0.1:8000 app (Docker) --> PostgreSQL (Docker)
Admin    --:22 (one /32)--> SSH tunnel --> Grafana, Prometheus, Alertmanager
```

## Layout

| Path | Contents | Task |
|---|---|---|
| `app/`, `db/`, `tests/` | FastAPI app, schema, integration tests | 1 |
| `Dockerfile`, `compose.yaml` | Container and local stack | 2 |
| `infra/` | Terraform: network, VM, static IP, IAM, S3, cloud-init, Nginx | 3, 5 |
| `scripts/s3_demo.sh` | Upload, access check, retrieval | 4 |
| `.github/workflows/`, `deploy/` | Test, build, store, deploy, verify, roll back | 6 |
| `monitoring/` | Prometheus, Grafana, exporters, Alertmanager | 7 |
| `scripts/mac_vm.sh` | Local Linux VM | Bonus |

## Run locally

```bash
cp .env.example .env        # replace both values
docker compose up --build
curl http://127.0.0.1:8000/readyz
```

## Deploy

```bash
cd infra
cp terraform.tfvars.example terraform.tfvars    # fill in
terraform init && terraform plan -out tfplan && terraform apply tfplan
```

Add the `github_variables` output as GitHub repository variables, then push to `main`.
Remove everything with `terraform destroy`.

## API

| Method and path | Auth | Purpose |
|---|---|---|
| `GET /app` | none | Fault list page |
| `GET /api/faults` | none | Latest 100 faults |
| `POST /api/faults` | `X-API-Token` | Report a fault |
| `POST /api/faults/{id}/resolve` | `X-API-Token` | Mark resolved |
| `GET /healthz`, `/readyz` | none | Liveness, readiness |

## Security measures

- No stored AWS keys in CI: GitHub OIDC, limited to this repository's `main` branch.
- SSH limited to one address, keys only, no root login. Pipeline deploys through SSM.
- IMDSv2 required; encrypted disk; private, versioned, encrypted S3 bucket that refuses plain HTTP.
- App runs as a non-root user and publishes only to loopback; `/metrics` is not proxied.
- Secrets are generated on the VM and kept out of Git and Terraform state.

## Known limitations

- **No HTTPS.** An API token sent to the public IP travels unencrypted. Send writes through an
  SSH tunnel (`ssh -L 8000:127.0.0.1:8000 ubuntu@IP`). Next step: a domain and a TLS certificate.
- Reads are public, so only sample data belongs here.
- One VM: a deploy causes a brief interruption, and a VM failure is an outage.
- PostgreSQL has no automated backup, and replacing the VM destroys its data.
- Terraform state is local; a team would use a remote backend with locking.
- Rollback restores the application image, not database schema changes.
- Monitoring runs on the machine it monitors, so it cannot report that machine being down.
- Image tags are pinned by version, not digest; GitHub Actions by major version, not commit SHA.
# facility-fault-log
