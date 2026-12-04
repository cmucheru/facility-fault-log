# Facility Fault Log

A small web application for reporting equipment faults in health facilities,
backed by PostgreSQL. It holds no patient data.

AI assistance: Claude generated the initial application, schema, tests and this README.

## Run locally

Requires Python 3.11 or newer and a running PostgreSQL.

```bash
psql -d postgres -c "CREATE ROLE faultlog LOGIN PASSWORD 'choose-a-password';"
psql -d postgres -c "CREATE DATABASE faultlog OWNER faultlog;"
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
export DATABASE_URL=postgresql://faultlog:choose-a-password@127.0.0.1:5432/faultlog
export API_TOKEN=$(openssl rand -hex 24)
uvicorn app.main:app --port 8000
```

Open http://127.0.0.1:8000/app

## Test

Create a separate database, point `DATABASE_URL` at it, then run `python -m pytest`.

## API

| Method and path | Token | Purpose |
|---|---|---|
| GET /app | no | Fault list page |
| GET /api/faults | no | Latest 100 faults |
| POST /api/faults | yes | Report a fault |
| POST /api/faults/{id}/resolve | yes | Mark a fault resolved |
| GET /healthz, /readyz | no | Liveness and database readiness |
| GET /metrics | no | Application metrics |

Send the token in the `X-API-Token` header.

## Run with Docker

```bash
cp .env.example .env
docker compose up -d --build
curl http://127.0.0.1:8000/readyz
```

Replace both values in `.env` before starting. The app is published on 127.0.0.1:8000 only,
and the database is not published to the host.

`docker compose down` keeps the database volume; `docker compose down -v` deletes the data.

## Cloud infrastructure (AWS)

Terraform in `infra/` creates a VPC, public subnet, security group, Ubuntu 24.04 VM and static IP
in eu-north-1. cloud-init installs Nginx and Docker, hardens SSH, enables ufw and publishes
the landing page: http://13.62.216.143

The `/app`, `/healthz` and `/readyz` links return 502 until the application is deployed in Task 6.

```bash
cd infra
cp terraform.tfvars.example terraform.tfvars   # set region, instance type, your IP and public key
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

SSH is limited to one address; if it changes, update `admin_cidr` and apply.
The VM has `prevent_destroy` set, and changes under `infra/templates/` would replace it.

## Cloud storage

Terraform creates a private S3 bucket with public access blocked, ACLs disabled, encryption,
versioning, a lifecycle rule and a policy refusing non-TLS requests.

```bash
bash scripts/s3_demo.sh "$(cd infra && terraform output -raw bucket)" eu-north-1
```

The script runs the AWS CLI in Docker using the sign-in stored in `~/.aws-faultlog`.

## Infrastructure as code

```mermaid
flowchart LR
  VPC --> IGW[Internet gateway]
  VPC --> Subnet
  VPC --> SG[Security group]
  SG --> Rules[Firewall rules]
  IGW --> RT[Route table]
  VPC --> RT
  RT --> Assoc[Route table association]
  Subnet --> Assoc
  Subnet --> VM
  SG --> VM
  Key[Key pair] --> VM
  Assoc -. depends_on .-> VM
  VM --> EIP[Static IP]
  IGW -. depends_on .-> EIP
  Bucket[S3 bucket] --> Controls[Access, encryption, versioning, lifecycle, policy]
```

Solid arrows are references that Terraform orders automatically; dotted arrows are explicit
`depends_on`. Tasks 3 and 4 were provisioned with this code. State is local and not committed.

## CI/CD

On each push to `main`, GitHub Actions tests the app, builds the image, uploads a release to S3 and
deploys it through AWS SSM. The server verifies the new version and rolls back if it is unhealthy.

OIDC is unavailable on this AWS project, so the pipeline uses an access key for an IAM user limited to
uploading releases and running commands on this one VM. The key should be deleted after the assessment.
