# terraform-aws-webapp

[![terraform](https://github.com/vijaydevops678/terraform-aws-webapp/actions/workflows/terraform.yml/badge.svg)](https://github.com/vijaydevops678/terraform-aws-webapp/actions/workflows/terraform.yml)
![Terraform](https://img.shields.io/badge/Terraform-%E2%89%A51.10-7B42BC?logo=terraform&logoColor=white)
![AWS provider](https://img.shields.io/badge/AWS%20provider-6.x-FF9900?logo=amazonwebservices&logoColor=white)

Production-style AWS infrastructure for a containerised web API, written as reusable Terraform modules.
It runs the **Tasks API** from [docker-app-stack](https://github.com/vijaydevops678/docker-app-stack)
(Flask + PostgreSQL, image published to GHCR) behind a load balancer, on auto-scaling EC2 servers,
with a managed PostgreSQL database.

Everything is checked in CI on every push: formatting, validation, **unit tests with mocked AWS**
(`terraform test`), linting (tflint) and a security scan (Trivy). No AWS account is needed for any of it.

## Architecture

```mermaid
flowchart TB
    user([User]) -->|HTTP / HTTPS| alb

    subgraph vpc["VPC 10.0.0.0/16 &mdash; 2 Availability Zones"]
        subgraph public["Public subnets"]
            alb["Application Load Balancer<br/>SG: 80/443 from allowed_cidrs"]
        end
        subgraph app["App subnets (private with NAT, public without)"]
            asg["Auto Scaling group: 1 to 3 EC2 (AL2023)<br/>Docker: tasks-api container<br/>SG: 8000 from the ALB only, no SSH"]
        end
        subgraph private["Private subnets"]
            rds[("RDS PostgreSQL 17<br/>encrypted, not public<br/>SG: 5432 from app servers only")]
        end
        alb -->|:8000| asg
        asg -->|:5432 TLS| rds
    end

    asg -.->|password at boot| sm["Secrets Manager<br/>(RDS-managed password)"]
    asg -.->|container logs| cw["CloudWatch Logs"]
    asg -.->|image pull| ghcr["ghcr.io/vijaydevops678/tasks-api"]
    ops([Operator]) -.->|Session Manager, no SSH| asg
```

| Layer | What Terraform creates |
|---|---|
| **Network** (`modules/network`) | VPC, public and private subnets in 2&ndash;3 AZs, internet gateway, route tables, optional NAT gateway, VPC flow logs to CloudWatch, default security group locked down |
| **Database** (`modules/database`) | RDS PostgreSQL 17 (gp3, encrypted, autoscaling storage), subnet group, security group, password generated and rotated by RDS in Secrets Manager |
| **Web** (`modules/web`) | Application Load Balancer, target group with health checks, launch template, Auto Scaling group with CPU target tracking and rolling instance refresh, IAM role, CloudWatch log group |
| **Bootstrap** (`bootstrap/`) | S3 bucket for Terraform state (versioned, encrypted, TLS only, native S3 locking) and a read-only IAM role GitHub Actions can assume with OIDC |

## Security decisions

- **No SSH, no keys.** Port 22 is closed everywhere; servers are reached with AWS Systems Manager Session Manager, which logs every session.
- **Least-privilege network paths.** Each security group only accepts traffic from the layer in front of it: internet &rarr; ALB &rarr; app (8000) &rarr; database (5432). Rules reference security groups, not IP ranges.
- **No passwords in code or state.** RDS generates the master password, keeps it in Secrets Manager (`manage_master_user_password`) and rotates it every 7 days. Servers read it into memory-backed `/run`, the container gets it as a read-only file, and a systemd timer picks up a rotated password within 5 minutes.
- **Hardened servers.** IMDSv2 required with hop limit 1 (containers can't steal the instance credentials), encrypted root volume, container runs read-only, as non-root, with all Linux capabilities dropped.
- **Encrypted everywhere.** RDS storage, EBS volumes and Terraform state are encrypted; the database connection uses TLS (`sslmode=require`); HTTPS with TLS 1.3 when a certificate is given.
- **Load balancer** drops invalid HTTP headers (request smuggling protection); HTTP redirects to HTTPS when a certificate is set.
- **CI can't change the account.** The GitHub Actions role is `ReadOnlyAccess` plus access to the state lock file, assumed with short-lived OIDC tokens and limited to this repository.
- **Every accepted Trivy finding is documented** inline (`#trivy:ignore:...`) next to the reason, for example the public load balancer.

## Repository layout

```text
.
├── bootstrap/                 # one-time: state bucket + GitHub OIDC plan role (local state)
├── environments/
│   └── dev/                   # root configuration: wires the three modules together
│       ├── backend.hcl.example
│       ├── terraform.tfvars.example
│       └── tests/             # plans the whole environment with a mocked provider
├── modules/
│   ├── network/               # VPC, subnets, routing, NAT, flow logs
│   ├── database/              # RDS PostgreSQL
│   └── web/                   # ALB, Auto Scaling group, IAM, boot script
│       └── templates/user_data.sh.tftpl
├── .github/workflows/terraform.yml
└── .tflint.hcl
```

Each module has its own `tests/*.tftest.hcl`. Adding a `staging` or `prod` environment means copying
`environments/dev` and changing a few inputs (for example `multi_az = true`, `deletion_protection = true`).

## Deploy it

> **Cost warning:** this creates billable resources. Destroy them when you're done (see below).

### Prerequisites

- Terraform 1.10 or newer and the AWS CLI, signed in (`aws sts get-caller-identity` works)
- The `tasks-api` image must be pullable: make the GHCR package public
  (GitHub &rarr; Packages &rarr; tasks-api &rarr; Package settings &rarr; Change visibility), or set `app_image` to another image

### 1. Bootstrap (once per AWS account)

```bash
cd bootstrap
terraform init
terraform apply
```

It prints `state_bucket` and `github_plan_role_arn`. If the account already has a GitHub OIDC provider,
run `terraform apply -var create_github_plan_role=false` instead.

### 2. Deploy the dev environment

```bash
cd ../environments/dev
cp backend.hcl.example backend.hcl            # set bucket = <state_bucket from step 1>
cp terraform.tfvars.example terraform.tfvars  # set allowed_cidrs to your IP
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan
terraform apply tfplan
```

The database takes about 5&ndash;10 minutes to create. Then allow 3&ndash;5 minutes for the servers to boot:

```bash
URL=$(terraform output -raw app_url)
curl "$URL/health"
curl "$URL/api/tasks"
curl -X POST "$URL/api/tasks" -H 'Content-Type: application/json' -d '{"title": "Deployed with Terraform"}'
```

Logs: CloudWatch log group `/app/tasks-dev/tasks-api`. Shell on a server, without SSH:

```bash
aws ssm start-session --target <instance-id>
```

### 3. Destroy

```bash
terraform destroy          # in environments/dev
```

The state bucket in `bootstrap/` is protected with `prevent_destroy` on purpose and costs a few cents a month.

### Cost (rough estimate)

With one server and no NAT gateway: about **2 USD a day** while it runs (load balancer, one `t3.micro`,
one `db.t4g.micro`, public IPv4 addresses). A NAT gateway (`enable_nat_gateway = true`) adds about
1&ndash;1.5 USD a day. Prices vary by region; check the [AWS Pricing Calculator](https://calculator.aws/).
New AWS accounts on the Free plan get credits that cover a short test like this.

## CI/CD

`.github/workflows/terraform.yml` runs on every push and pull request:

| Job | What it checks |
|---|---|
| **fmt, validate, test** | `terraform fmt -check`, then `init`, `validate` and `terraform test` for every module and root configuration (mocked AWS provider, no credentials) |
| **tflint** | Recommended rules plus naming, documentation and module-structure rules, and the AWS ruleset (invalid instance types, engine versions, ...) |
| **trivy config scan** | Security misconfigurations, fails on HIGH or CRITICAL |
| **plan (dev)** | Optional real `terraform plan` against AWS with the read-only OIDC role. Runs once the repository variables `AWS_PLAN_ROLE_ARN` and `TF_STATE_BUCKET` are set (Settings &rarr; Secrets and variables &rarr; Actions &rarr; Variables). The plan appears in the job summary |

Dependabot keeps the AWS provider and the GitHub Actions up to date.

### Run the checks locally

```bash
terraform fmt -recursive
for d in modules/network modules/database modules/web bootstrap environments/dev; do
  terraform -chdir=$d init -backend=false && terraform -chdir=$d validate && terraform -chdir=$d test
done
tflint --init && tflint --recursive --config "$(pwd)/.tflint.hcl"
trivy config .
```

## Tests

The `terraform test` suites run `plan` against a mocked AWS provider and assert on the result, for example:

- subnets are spread over different AZs and never hand out public IPs; the NAT gateway is off by default
- the database is never public, is encrypted, and only the app servers' security group can reach it
- IMDSv2 is required, the root volume is encrypted, the container runs read-only with all capabilities dropped
- without a certificate HTTP forwards; with one, HTTP redirects to a TLS 1.3 HTTPS listener
- invalid inputs (a `/24` VPC, one subnet for RDS, `desired_capacity` above `max_size`) are rejected
- the CI role is read-only and only this repository can assume it

## Design choices

- **EC2 + Auto Scaling instead of ECS or EKS** keeps the moving parts visible (launch template, boot script,
  health checks, rolling refresh); the same modules can later swap the web layer for ECS Fargate.
- **No NAT gateway by default.** It is the most expensive part of a small VPC. Without it the app servers
  get public IPs for outbound traffic, but their security group still only accepts traffic from the load balancer.
  Set `enable_nat_gateway = true` to move them into private subnets.
- **S3 native state locking** (`use_lockfile = true`) instead of a DynamoDB table: one less resource to manage.
- **Schema setup at boot** is idempotent and guarded by a PostgreSQL advisory lock, so several servers can start at once.

## Next steps

- [ ] HTTPS with a Route 53 domain and an ACM certificate created by Terraform
- [ ] `prod` environment: Multi-AZ RDS, NAT gateway, deletion protection
- [ ] Apply from CI on merge to `main`, with a manual approval environment
- [ ] Web layer on ECS Fargate as an alternative module
