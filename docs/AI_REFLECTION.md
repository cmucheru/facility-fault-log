# AI reflection

1. What AI was used for across the tasks? (per task)
- Task 1: generating app code, tidying up docs section for task 1
- Task 2: generating Dockerfile, compose file, tidying up docs section for task 2
- Task 3: Scaffolding [Infra](infra) folder structure and initial `.tf` files, tidying up docs section for task 3
- Task 4: Scaffolding storage.tf, s3_demo.sh script, tidying up docs section for task 4
- Task 5: Verifying infra files correctness, tidying up docs section for task 5
- Task 6: Scaffolding deploy files compose.prod.yaml, deploy script, workflow, tidying up docs section for task 6
- Task 7: Setting up configuration files for monitoring files, tidying up docs section for task 7
- Task 8: Scaffolding vm_create.sh, checking VirtualBox terminal commands, tidying up docs section for task 8 (bonus)

2. Which tools did you use, including any spec-driven or agent workflow framework? How did the workflow actually run?
- Claude chat for scaffolding files, explain concepts, tasks planning, and docs review.
- Workflow run: task wording, Claude scaffolded files, I checked tasks criteria, ran every command and debugged hard errors from the terminal 
- No framework used.

3. One example where an AI suggestion improved your work. What did you prompt it with?
- Building through tasks 3-5 through a shared set of code (`/infra`), thereby avoiding a manual setup of tasks and enabling tasks 3-5 to be repeatable, and trackable for resources configured in Terraform. 
- Prompt: `scaffold task 3 files from the aws resources information`
- Checking how it would work: `tf plan` `tf apply`. `tf plan` listed the resources to add, `tf apply` created them, and a later `tf plan` showed nothing to change.
- `tf` is the shortcut for the Docker command via terminal aliasing.

4. One example where AI output was wrong, incomplete or subtly unsafe, and how you caught it.
- AI scaffolded vm lifecycle initially without a `prevent_destroy` set. Any changes to templates or Nginx would destroy the VM for `tf apply`.
- I noticed this via `tf plan` which indicated a vm destroy.

5. Two decisions you made without AI, and why you trusted your own judgment.
- Choosing the Cloud provider - experience working with AWS services  such as EC2  and S3, picked from cloud provider options in task and had credits
- Using my local machine for development instead of GitHub Codespaces which AI suggested. The local development environment is free and familar.

6. One part of your code, configuration or infrastructure you would struggle to defend, and why.
I would struggle to defend the AWS login pipeline. While in a real company it needs OIDC, this project uses IAM. 
OIDC would enable GitHub to issue token for AWS issued temporary credentials . The AWS account on this project had OIDC restricted. I never configured or tested the OIDC. I would need to research on GitHub's and AWS's OIDC documentation.