# Facility Fault Log
A small web application for reporting equipment faults in health facilities. It holds no patient data.

## Tasks
Clone the repository.
This readme assumes a MacOS or Linux distro development computer. For Windows commands, use to the equivalent commands.

### Task 1: Version control and web application
Pre-requisites: Python 3.11 or newer,PostgreSQL 17

Running the App
set up a virtual environment:
```bash
python3 -m venv .venv
source .venv/bin/activate
```
install dependencies:
```bash
pip install -r requirements-dev.txt
```
create `faultlog` user, `faultlog` database:
```bash
psql -d postgres -c "CREATE ROLE faultlog LOGIN PASSWORD 'choose-a-password';"
psql -d postgres -c "CREATE DATABASE faultlog OWNER faultlog;"
```
export the DATABASE_URL and the API_TOKEN:
```bash
export DATABASE_URL=postgresql://faultlog:choose-a-password@127.0.0.1:5432/faultlog
openssl rand -hex 24
export API_TOKEN="paste-your-generated-token-here"
``` 
Copy the API_TOKEN somewhere. You need it in every terminal that calls the API.
Run the web application
```bash
uvicorn app.main:app --port 8000
```
The `cURL` command is used here for POST and API_TOKEN is required:

- Report a fault (note the "id" in the reply)
```bash
curl -X POST http://127.0.0.1:8000/api/faults \
  -H "X-API-Token: $API_TOKEN" -H "Content-Type: application/json" \
  -d '{"facility":"Clinic A","equipment":"Autoclave","description":"Does not heat up","severity":"high"}'
```
- List faults
```bash
curl http://127.0.0.1:8000/api/faults
```
- Resolve it (use the id from the previous reply of cURL)
```bash
curl -X POST http://127.0.0.1:8000/api/faults/1/resolve \
  -H "X-API-Token: $API_TOKEN"
```

visit `http://127.0.0.1:8000/app` to view faults
visit `http://127.0.0.1:8000/healthz` for liveness check
visit `http://127.0.0.1:8000/readyz` for readiness check


### Running integration tests:

create `faultlog_test` database with owner `faultlog`:
```bash
psql -d postgres -c "CREATE DATABASE faultlog_test OWNER faultlog;"
```
export the DATABASE_URL:
```bash
export DATABASE_URL=postgresql://faultlog:choose-a-password@127.0.0.1:5432/faultlog_test
``` 
run the tests:
```bash
python -m pytest -q
```

### Task 2: Containerization with Docker
#### Build and run
```bash
cp .env.example .env               
docker build -t faultlog-app .    
docker compose up --build -d       
docker compose ps                  
curl http://127.0.0.1:8000/readyz 
```

Stop: `docker compose down` (add `-v` to also delete the database volume).

### Task 3: Cloud infrastructure (AWS)
#### Prerequisites: AWS account, Docker, cURL, and ssh
Rather than configuring resources manually in the AWS Console, Terraform automates provisioning a hardened Ubuntu 24.04 LTS virtual machine inside a dedicated VPC, fronted by a static Elastic IP and configured on first boot via cloud-init. 
While these resources can be created by hand, Terraform ensures the environment is repeatable, version-controlled, and consistent across deployments.
All AWS CLI and Terraform commands in this guide run inside official Docker containers.
Command-line aliasing is recommended for long commands but is optional. 

See [Infra](infra) for Cloud Infrastructure Configuration.

#### Step 1: Generate an SSH Key Pair & Pull Tool Images

1. Generate a dedicated `ed25519` SSH key pair for this VM:

```bash
   ssh-keygen -t ed25519 -f ~/.ssh/faultlog -C "faultlog"
```
2. Pull the official AWS CLI and Terraform Docker images and verify their versions:
```bash
   docker pull amazon/aws-cli
   docker pull hashicorp/terraform:1.13

   docker run --rm amazon/aws-cli --version
   docker run --rm hashicorp/terraform:1.13 version
```
#### Step 2: Authenticate with AWS (Containerized CLI)
1. Create a locked-down directory (`0700`) on your host machine to store your AWS session credentials:
```bash
   mkdir -p ~/.aws-faultlog && chmod 700 ~/.aws-faultlog
```
2. Sign in interactively using `aws login --remote`
```bash
    docker run --rm -it -v ~/.aws-faultlog:/root/.aws amazon/aws-cli login --remote --region YOUR-REGION
```
Follow the verification URL and code prompt in your browser to complete login.

3. Confirm your credentials work
```bash
   docker run --rm -v ~/.aws-faultlog:/root/.aws amazon/aws-cli sts get-caller-identity --query Arn --output text 
```
#### Step 3: Configure Terraform Variables

1. Copy the example variables file:
```bash
   cp infra/terraform.tfvars.example infra/terraform.tfvars
```

2. Find your current public IPv4 address (required in `/32` CIDR format to lock down SSH port `22`):
```bash
curl -4 -s https://checkip.amazonaws.com
```

3. Print your public SSH key so you can paste it into `terraform.tfvars`:
```bash
   cat ~/.ssh/faultlog.pub
```

4. Edit `terraform.tfvars` (never commit this file to Git):
```hcl
   region         = "your-region" 
   instance_type  = "your-instance-type"
   admin_cidr     = "YOUR.PUBLIC.IP.ADDRESS/32"
   ssh_public_key = "your-ssh_public_key"
```

#### Step 4: Provision the Infrastructure

1. **Export temporary credentials from the AWS CLI session into your current shell** (required because `hashicorp/terraform:1.13` does not directly read `aws login --remote` cache files):

```bash
   eval "$(docker run --rm -v ~/.aws-faultlog:/root/.aws amazon/aws-cli configure export-credentials --format env)"
```

2. **Initialize Terraform:**
```bash
   docker run --rm -it \
     -e AWS_ACCESS_KEY_ID -e AWS_SECRET_ACCESS_KEY -e AWS_SESSION_TOKEN \
     -v "$PWD/infra":/work -w /work \
     hashicorp/terraform:1.13 init
```

3. **Create and Save an Execution Plan:**
```bash
   docker run --rm -it \
     -e AWS_ACCESS_KEY_ID -e AWS_SECRET_ACCESS_KEY -e AWS_SESSION_TOKEN \
     -v "$PWD/infra":/work -w /work \
     hashicorp/terraform:1.13 plan -out=tfplan
```

4. **Apply the Plan:**
```bash
   docker run --rm -it \
     -e AWS_ACCESS_KEY_ID -e AWS_SECRET_ACCESS_KEY -e AWS_SESSION_TOKEN \
     -v "$PWD/infra":/work -w /work \
     hashicorp/terraform:1.13 apply tfplan
```

#### Step 5: Verify Deployment & Success Criteria

Wait ~60–90 seconds after `apply` finishes so `cloud-init` completes package installation, firewall setup, and Nginx configuration.

1. **Verify Static Elastic IP & Custom Nginx Landing Page (`80/tcp`):**
```bash
   STATIC_IP=$(docker run --rm -v "$PWD/infra":/infra -v ~/.aws-faultlog:/root/.aws -w /infra hashicorp/terraform:1.13 output -raw static_ip)
   curl -i "http://${STATIC_IP}"
```
   *Expected:* `HTTP/1.1 200 OK` serving the HTML from `templates/index.html`.

2. **Verify SSH Access (`22/tcp`) Using Your `~/.ssh/faultlog` Key:**
```bash
   ssh -i ~/.ssh/faultlog ubuntu@"${STATIC_IP}"
```

3. **SSH into the VM and verify Cloud-Init, Host Firewall, and Services Inside the VM:**
```bash
   cloud-init status --wait       
   sudo ufw status verbose        
   sudo systemctl status nginx    
```

SSH is limited to one address; if it changes, run `curl -4 -s https://checkip.amazonaws.com` to find public IP, update `admin_cidr` variable and apply.
The VM has `prevent_destroy` set, and changes under `infra/templates/` would refuse the plan with error. Such changes force a replacement, which prevent_destroy blocks (and the database on it would be lost)


### Task 4: Cloud storage and networking

Terraform creates a private S3 bucket with public access blocked, ACLs disabled, encryption,
versioning, a lifecycle rule and a policy refusing non-TLS requests.
See [storage.tf](infra/storage.tf)

Read the bucket name from Terraform's outputs.
```bash
BUCKET=$(docker run --rm -v "$PWD/infra":/work -w /work hashicorp/terraform:1.13 output -raw bucket | tr -d '\r')
```
Run [s3 demo](scripts/s3_demo.sh). 
```bash
bash scripts/s3_demo.sh "$BUCKET" YOUR_REGION
```

The script runs the AWS CLI in Docker using the sign-in stored in `~/.aws-faultlog`.

### Task 5: Infrastructure as code (IaC)
Refer to [Infra](infra) for IaC scripts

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

### Task 6: CI/CD Pipeline (GitHub Actions + AWS S3 & SSM)
On each push to `main`, GitHub Actions tests the app, builds the image, uploads a release to S3 and
deploys it through AWS SSM. The server verifies the new version and rolls back if it is unhealthy.

OIDC is unavailable in this AWS account (a policy blocks creating identity providers).
Restart `amazon-ssm-agent` on the EC2 instance so it immediately picks up the IAM instance profile 

```bash
ssh -i ~/.ssh/faultlog ubuntu@"<STATIC_IP>" 'sudo snap restart amazon-ssm-agent'
sleep 60
docker run --rm -v ~/.aws-faultlog:/root/.aws amazon/aws-cli \
  ssm describe-instance-information --region <AWS_REGION> \
  --query 'InstanceInformationList[].PingStatus' --output text
```
Get AWS_REGION, ARTIFACT_BUCKET, INSTANCE_ID, APP_URL and add them to Actions variables in the settings of your GitHub repo
```bash
docker run --rm -v "$PWD/infra":/work -w /work hashicorp/terraform:1.13 output github_variables
```

Create AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY and add them to Actions secrets section in the settings of your GitHub repo
```bash
read AKID SECRET <<< "$(docker run --rm -v ~/.aws-faultlog:/root/.aws amazon/aws-cli iam create-access-key --user-name faultlog-github-deploy --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text | tr -d '\r')"
echo $AKID
echo $SECRET
```
Test with some file changes needing some commit. Checkout the Actions in GitHub repository.

### Task 7: Site reliability engineering (SRE)
- Verify if monitoring tools (Prometheus, Grafana, AlertManager, Node exporter and blackbox) are up 
```bash
 ssh -i ~/.ssh/faultlog ubuntu@YOUR-STATIC-IP 'docker ps 2>/dev/null || sudo docker ps; free -h'
 ```
- Open a tunnel for Prometheus, Grafana, AlertManager
```bash
ssh -N -i ~/.ssh/faultlog -L 3000:localhost:3000 -L 9090:localhost:9090 -L 9093:localhost:9093 ubuntu@YOUR-STATIC-IP
```
Run a drill, for example stop the database:
```bash
ssh -i ~/.ssh/faultlog ubuntu@YOUR-SERVER-IP 'sudo docker stop faultlog-db-1'
```
#### Add email support for notifications
- Generate App password for the email 
- Edit [Monitoring configuration](monitoring/alertmanager.yml) 
- SSH and store account password in the server
```bash
sh -i ~/.ssh/faultlog ubuntu@YOUR-SERVER-IP
read -rsp "App password: " p; echo
sudo install -d -m 700 /opt/app/secrets
printf %s "$p" | tr -d " " | sudo tee /opt/app/secrets/smtp_password >/dev/null
sudo chmod 644 /opt/app/secrets/smtp_password
unset p
```
- Commit, push and verify actions
- Run a drill, for example stop the database
- Restart the database and observe the monitoring tools and the email for the resolved issues.

### Task 8: Local Virtual Machine (VirtualBox)
Rather than clicking through a manual OS installer, the local Linux VM is provisioned automatically in Virtualbox using an official Ubuntu 24.04 cloud image and a `cloud-init` seed ISO (`cidata`).

Pre-requisite: Virtualbox, 2vCPU, 2 RAM and 10 GB disk
### Reproducing the VM

1.**Download and verify the Ubuntu 24.04 cloud image** 
```bash
cd vm
curl -fL -C - -O https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.vmdk
curl -fL -O https://cloud-images.ubuntu.com/noble/current/SHA256SUMS
shasum -a 256 -c --ignore-missing SHA256SUMS
cd ..
```
2. **Generate a dedicated SSH key pair and paste the contents of `~/.ssh/faultlog_vm.pub` into `vm/seed/user-data`:**
```bash
   ssh-keygen -t ed25519 -f ~/.ssh/faultlog_vm -C "faultlog-vm"
   cat ~/.ssh/faultlog_vm.pub
```

3. **Build the `cloud-init` seed ISO** (on macOS with `hdiutil`, or `cloud-localds` / `genisoimage` on Linux):
```bash
   hdiutil makehybrid -iso -joliet -default-volume-name cidata -o vm/seed.iso vm/seed
```
4. **create and start the VM in headless mode:**
```bash
   bash scripts/vm_create.sh
   VBoxManage startvm faultlog-vm --type headless
```
5. **Connect via SSH** and verify system resources:
```bash
   ssh -i ~/.ssh/faultlog_vm -o IdentitiesOnly=yes -p 2222 devops@127.0.0.1
```
### More Info
**LIve site public URL:**
See [http://13.62.216.143](http://13.62.216.143)
**Site has no certificate, proceed to visit*

**Fault page URL:**
See [http://13.62.216.143/app](http://13.62.216.143/app)

**For app health:**
See [http://13.62.216.143/healthz](http://13.62.216.143/healthz)

**For app readiness:**
See [http://13.62.216.143/readyz](http://13.62.216.143/readyz)

**API documentation:**
See [API documentation](docs/API.md)

**Incident response:** 
See [Incident response](docs/INCIDENT_RESPONSE.md)

**Approaches, AI, Time and Challenges Per Task and Limitations:** 
See [Task approaches](docs/APPROACH.md)

**AI reflection:** 
See [AI Reflection](docs/AI_REFLECTION.md)

**My working progress step by step:**
See [Working progress](docs/evidence/)