# ECS Demo: my CV on Fargate, behind an ALB + WAF (Terraform + GitHub Actions)

An ECS version of the [EC2 web app demo](https://github.com/onionstom/Demo). It serves my CV from two load-balanced Fargate tasks behind an Application Load Balancer, with a WAFv2 web ACL in front. The container image is built, smoke-tested, scanned and rolled out by GitHub Actions. You can bring it up for a demo and tear it down again afterwards.

```mermaid
flowchart LR
    subgraph CI[GitHub Actions]
      B[build + smoke test] --> P[push :sha + :latest]
    end
    P -->|OIDC role| ECR[(ECR<br/>scan on push)]
    P -->|force new deployment| SVC
    U((Visitor)) -->|HTTPS| R53[Route53<br/>ecs-demo.tomonions.co.uk]
    R53 --> WAF[WAFv2 web ACL<br/>rate limit + AWS managed rules]
    WAF --> ALB[Application Load Balancer<br/>public subnets, 2 AZs]
    subgraph VPC 10.20.0.0/16
      ALB -->|:80, ALB SG only| T1[Fargate task<br/>private subnet AZ a]
      ALB -->|:80, ALB SG only| T2[Fargate task<br/>private subnet AZ b]
      SVC[ECS service] -.-> T1 & T2
      T1 & T2 -->|image pull, logs| NAT[NAT gateway]
    end
    NAT --> ECR
    T1 & T2 -.-> CW[CloudWatch Logs<br/>+ Container Insights]
    WAF -.-> WL[WAF logs]
```

## Repo layout

| Path | What it is | Lifecycle |
|---|---|---|
| `bootstrap/` | ECR repo + GitHub OIDC deploy role (TFC workspace `ECS_Demo_Bootstrap`) | Apply once and keep. It costs pennies, and the image survives demo teardowns. |
| `.` + `modules/ecs_web_app/` | VPC, ALB, WAF, ECS, DNS (TFC workspace `ECS_Demo`) | `apply` before the demo, `destroy` after. |
| `app/` | The CV site: nginx-alpine, hardened config, static page, and a startup hook that reads ECS task metadata | Built by CI. |
| `.github/workflows/deploy-app.yml` | Build → smoke test → push to ECR → scan summary → rolling deploy | Runs on changes to `app/`. |
| `.github/workflows/terraform.yml` | `fmt` / `validate` / `tflint` for both stacks | Runs on every push and PR. |

## What gets built

| Area | Resources |
|---|---|
| **Network** | Dedicated VPC across 2 AZs. Public subnets hold the ALB and NAT; private subnets hold the tasks. There's one NAT gateway, and the default SG is locked down. |
| **Load balancing** | Internet-facing ALB with an `ip` target group. HTTP redirects to HTTPS using ACM with a TLS 1.3 policy, and invalid headers are dropped. |
| **ECS** | Fargate cluster with Container Insights. The service runs 2 tasks spread across AZs, with a deployment circuit breaker and auto-rollback, ECS Exec enabled, and container and ALB health checks. |
| **Scaling** | Target tracking on average CPU (60%), scaling between 2 and 4 tasks. |
| **WAF** | Per-IP rate limit (100 requests/min, returns 429), plus AWS managed rule groups: IP reputation, Common rule set (OWASP-style), Known bad inputs (Log4Shell etc.) and SQLi. Logs go to CloudWatch. |
| **IAM** | Separate execution and task roles. The task role has least privilege (ECS Exec only), with confused-deputy conditions. The GitHub deploy role is OIDC-only, limited to `main` of this repo, and can only push to this ECR repo and update this one service. |
| **Registry** | ECR with scan-on-push and a lifecycle policy keeping the last 10 images. Each build is tagged with its git SHA plus `latest`. |
| **DNS** | `ecs-demo.tomonions.co.uk` alias to the ALB, plus an ACM cert validated by DNS. This is optional: set `domain_name = ""` to skip it and use plain HTTP on the ALB DNS name. |

The page shows a small badge with the **task ID, AZ and build SHA** that answered the request. Refresh and you'll see the ALB switch between tasks. During a deploy you'll see the build SHA roll over.

## Prerequisites

- Terraform >= 1.6 and `terraform login` for Terraform Cloud (org `TomOnionsTesting`).
- AWS credentials on **both** TFC workspaces (`ECS_Demo_Bootstrap` and `ECS_Demo`). A TFC variable set shared by both is easiest. [Dynamic OIDC credentials](https://developer.hashicorp.com/terraform/cloud-docs/workspaces/dynamic-provider-credentials/aws-configuration) are better than static keys.
- For DNS/TLS, the `tomonions.co.uk` public hosted zone must already exist in the target account.
- For `demo.sh exec`, you need the AWS CLI and the Session Manager plugin installed locally.

## First-time setup (once)

```bash
# 1. Long-lived bits: ECR repo + GitHub deploy role
terraform -chdir=bootstrap init
terraform -chdir=bootstrap apply
terraform -chdir=bootstrap output github_deploy_role_arn
#    If the account already has a GitHub OIDC provider: -var create_github_oidc_provider=false

# 2. In GitHub: Settings > Secrets and variables > Actions > Variables
#    New repository variable  AWS_DEPLOY_ROLE_ARN = <role ARN from above>

# 3. Push the first image: Actions > deploy-app > Run workflow (on main)
```

## Run the demo

```bash
terraform init
terraform apply          # ~5-8 min (NAT gateway + ACM validation are the slow bits)

terraform output app_url
bash scripts/demo.sh lb     # requests spread across tasks / AZs
bash scripts/demo.sh waf    # XSS / SQLi / Log4Shell -> 403
bash scripts/demo.sh rate   # trip the rate limit -> 429
bash scripts/demo.sh exec   # shell into a running task
bash scripts/demo.sh scale 4

terraform destroy        # when you're done (bootstrap stays)
```

### Live deploy

1. In one terminal: `bash scripts/demo.sh watch`
2. Edit anything in `app/site/index.html`, commit and push to `main` (the GitHub web editor is fine).
3. The workflow builds, smoke-tests, pushes to ECR and forces a new deployment. In the watch output you'll see responses switch from the old build SHA to the new one with no failed requests: new tasks pass ALB health checks before the old ones drain.

### Variables (root)

| Name | Default | Notes |
|---|---|---|
| `region` | `eu-west-1` | Must match bootstrap |
| `name` | `ecs-demo` | Resource name prefix, max 20 chars. Must match bootstrap (it's the ECR repo name) |
| `image_tag` | `latest` | Pin to a git SHA to run a specific build |
| `enable_waf` | `true` | Toggle the web ACL |
| `domain_name` | `tomonions.co.uk` | `""` disables Route53, ACM and HTTPS |
| `subdomain` | `ecs-demo` | |

## Demo talking points

- **Why Fargate over EC2 launch type:** there's no instance patching, AMI management or cluster capacity planning, and you pay per task-second. The trade-off is less control (no GPUs or daemonsets, for example) and a higher unit cost at steady scale.
- **awsvpc networking:** each task gets its own ENI and IP. That's why the target group is `target_type = "ip"`, and why SGs apply per task rather than per host.
- **SG chaining:** tasks only accept traffic from the ALB's security group, not from a CIDR. Nothing can reach a task directly.
- **Two roles:** the execution role is used by the ECS agent (pull the image, write logs). The task role is used by the app's own AWS calls.
- **Keyless CI:** GitHub Actions gets short-lived AWS credentials via OIDC. The trust policy pins the repo *and* branch, so a fork or feature branch can't deploy. No access keys sit in GitHub secrets.
- **Split state:** ECR and the deploy role live in a separate long-lived stack, so tearing down the demo doesn't delete the image or break CI.
- **Safe deploys:** the rolling deployment uses 50%/200% min/max. The circuit breaker rolls back automatically if new tasks never go healthy. CI smoke-tests the image before it ever reaches ECR. Deregistration delay is dropped to 15s so deploys are quick.
- **`ignore_changes = [desired_count]`:** once the service exists, autoscaling owns the task count, so Terraform doesn't fight it.
- **WAF:** the rate rule comes first and is cheap (2 WCU). Managed groups use `override_action { none {} }`. In production you'd usually roll new groups out with `count {}` first, check the logs for false positives, then enforce.
- **Hardened container:** strict CSP and security headers, `server_tokens off`, and no-cache on the per-task endpoints so the load-balancing demo can't be fooled by a cache.
- **What I'd change for production:** deploy by immutable SHA or digest (render a new task definition revision per build) rather than forcing a redeploy of `:latest`; use an IMMUTABLE ECR repo; block deploys on critical scan findings; run nginx non-root with a read-only root filesystem; use a NAT per AZ; send ALB access logs to S3; and start the WAF in count mode.

## Rough cost

The demo stack in eu-west-1 is roughly **$0.12/hour** while running. The NAT gateway, ALB and WAF are the bulk of that; two 0.25 vCPU tasks are pennies. The bootstrap stack costs ECR storage only (a few pence a month). Run `terraform destroy` after the demo.
