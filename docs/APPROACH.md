# AI use, - Approach, - Challenges and Limitations

## Task 1: Version control and web app
- Time: 5 hrs
- AI used for: Generating application, schema
- Approach: Scaffold app, check for app correctness against task requirements and basic requirements: auth, security etc, create database, run app and tests, push work to remote.
- Challenges: No challenge

## Task 2: Containerization
- Time: 4 hours
- AI used for: Dockerfile, compose files, commands correctness
- Approach: Scaffold files, check files against task requirements, Dockerize app, check app if its running, push code to remote.
- Challenges: A first failed build which I diagnosed as network failure. Corrected.

## Task 3: Cloud infrastructure
- Time: 6 hours
- AI used for: Scaffolding [Infra](infra) folder structure and initial `.tf` files
- Approach: Scaffold [Infra](infra),filled `terraform.tfvars`, ran `init`,`plan` and `apply`, check generated files against task requirements
- Challenges: My ISP changed my IP, so SSH timed out because admin_cidr still held the old one. I updated admin_cidr, ran tf plan, then tf apply.

## Task 4: Storage and networking
Time: 2 hours
- AI used for: Scaffolding storage.tf, s3_demo.sh script
- Approach: Scaffolding files (`storage.tf`,`s3_demo.sh`), check the files correctness, getting bucket information, run the script,  verifying successful upload, access settings, restriction on anonymous request, authenticated downloads and integrity chck, temporary access with a 60 second presigned url and object version, verifying objects in server (all verified), push code to remote
- Challenges: No challenge.

## Task 5: Infrastructure as code
Time: 2 hours 
- AI used for: Verifying infra files correctness
- Approach: Run `tf plan`, `tf state list` to verify IaC, verify `/infra` against task requirements, push to remote
- Challenges: No challenge


## Task 6: CI/CD
Time: 5 hours
- AI used for: Scaffolding deploy files compose.prod.yaml, deploy script, workflow 
- Approach: Scaffold the files, set up project Actions secrets and variables in  the remote, pushing code to remote, checking ci-cd status in remote, restarting SSM agent
- Challenges: Failed first build; which I diagnosed it as missing secret. Corrected.

## Task 7: SRE
Time: 4 hours
- AI used for: Setting up configuration files for monitoring files
- Approach: Scaffold configuation files, checking files against task requirements, pushing the files to server via the ci-cd pipeline, verifying running containers, checking alerts in the tools via browser, 
drilling, notification set up via email.
- Challenges: No challenge

## Bonus: Virtualization
Time: 3 hours
- AI used for: Scaffolding vm_create.sh, checking VirtualBox terminal commads
- Approach:  Deciding on VM features based on available resources of host machine, running commands, checking the VM against task requirements
- Challenges: No challenge.

## Limitations in this project -  what refinements would look like
- Task 1 and 2 -  app is scoped to task requirements only; it has no features like migration, db backup
- Task 6 -  on an enterprise app, OIDC is preffered over IAM, the AWS role used on this projected restricted OIDC so IAM was chosen
- Task 7 - incidences are intentionally created
