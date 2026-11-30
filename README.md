# ECS Demo: Fargate behind an ALB + WAF (Terraform)

An ECS version of the [EC2 web app demo](https://github.com/onionstom/Demo). It runs two load-balanced Fargate tasks behind an Application Load Balancer, with a WAFv2 web ACL in front. You can bring it up for a demo and tear it down again afterwards.

```mermaid
flowchart LR
    U((User)) -->|HTTPS| R53[Route53<br/>ecs-demo.tomonions.co.uk]
    R53 --> WAF[WAFv2 web ACL<br/>rate limit + AWS managed rules]
    WAF --> ALB[Application Load Balancer<br/>public subnets, 2 AZs]
    subgraph VPC 10.20.0.0/16
      ALB -->|:80, ALB SG only| T1[Fargate task<br/>private subnet AZ a]
      ALB -->|:80, ALB SG only| T2[Fargate task<br/>private subnet AZ b]
      T1 & T2 -->|image pull, logs| NAT[NAT gateway]
    end
    T1 & T2 -.-> CW[CloudWatch Logs<br/>+ Container Insights]
    WAF -.-> WL[WAF logs]
```

## What gets built

| Area | Resources |
|---|---|
| **Network** | Dedicated VPC across 2 AZs. Public subnets hold the ALB and NAT; private subnets hold the tasks. There's one NAT gateway, and the default SG is locked down. |
| **Load balancing** | Internet-facing ALB with an `ip` target group. HTTP redirects to HTTPS using ACM with a TLS 1.3 policy, and invalid headers are dropped. |
| **ECS** | Fargate cluster with Container Insights. The service runs 2 tasks spread across AZs, with a deployment circuit breaker and auto-rollback, ECS Exec enabled, and container and ALB health checks. |
| **Scaling** | Target tracking on average CPU (60%), scaling between 2 and 4 tasks. |
| **WAF** | Per-IP rate limit (100 requests/min, returns 429), plus AWS managed rule groups: IP reputation, Common rule set (OWASP-style), Known bad inputs (Log4Shell etc.) and SQLi. Logs go to CloudWatch. |
| **IAM** | Separate execution and task roles. The task role has least privilege (ECS Exec only), with confused-deputy conditions. |
| **DNS** | `ecs-demo.tomonions.co.uk` alias to the ALB, plus an ACM cert validated by DNS. This is optional: set `domain_name = ""` to skip it and use plain HTTP on the ALB DNS name. |

The app is stock `nginx:stable-alpine`. A startup script writes a page showing which **task ID, AZ and private IP** served the request, with a colour stripe per task. Refresh the page and you'll see the ALB switch between tasks.

## Prerequisites

- Terraform >= 1.6 and `terraform login` for Terraform Cloud (org `TomOnionsTesting`).
- A Terraform Cloud workspace called `ECS_Demo` with AWS credentials. You can use the environment variables `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`, or preferably [dynamic OIDC credentials](https://developer.hashicorp.com/terraform/cloud-docs/workspaces/dynamic-provider-credentials/aws-configuration).
- For DNS/TLS, the `tomonions.co.uk` public hosted zone must already exist in the target account.
- For `demo.sh exec`, you need the AWS CLI and the Session Manager plugin installed locally.

## Run it

```bash
terraform init
terraform plan
terraform apply          # ~5-8 min (NAT gateway + ACM validation are the slow bits)

terraform output app_url
./scripts/demo.sh lb     # requests spread across tasks / AZs
./scripts/demo.sh waf    # XSS / SQLi / Log4Shell -> 403
./scripts/demo.sh rate   # trip the rate limit -> 429
./scripts/demo.sh exec   # shell into a running task
./scripts/demo.sh scale 4

terraform destroy        # when you're done
```

### Variables (root)

| Name | Default | Notes |
|---|---|---|
| `region` | `eu-west-1` | |
| `name` | `ecs-demo` | Resource name prefix, max 20 chars |
| `enable_waf` | `true` | Toggle the web ACL |
| `domain_name` | `tomonions.co.uk` | `""` disables Route53, ACM and HTTPS |
| `subdomain` | `ecs-demo` | |

## Demo talking points

- **Why Fargate over EC2 launch type:** there's no instance patching, AMI management or cluster capacity planning, and you pay per task-second. The trade-off is less control (no GPUs or daemonsets, for example) and a higher unit cost at steady scale.
- **awsvpc networking:** each task gets its own ENI and IP. That's why the target group is `target_type = "ip"`, and why SGs apply per task rather than per host.
- **SG chaining:** tasks only accept traffic from the ALB's security group, not from a CIDR. Nothing can reach a task directly.
- **Two roles:** the execution role is used by the ECS agent (pull the image, write logs). The task role is used by the app's own AWS calls.
- **Safe deploys:** the rolling deployment uses 50%/200% min/max. The circuit breaker rolls back automatically if new tasks never go healthy. Deregistration delay is dropped to 15s so deploys are quick.
- **`ignore_changes = [desired_count]`:** once the service exists, autoscaling owns the task count, so Terraform doesn't fight it.
- **WAF:** the rate rule comes first and is cheap (2 WCU). Managed groups use `override_action { none {} }`. In production you'd usually roll new groups out with `count {}` first, check the logs for false positives, then enforce.
- **What I'd change for production:** a NAT per AZ (or VPC endpoints for ECR/Logs/SSM with images in private ECR), HTTPS between ALB and tasks if required, ALB access logs to S3, an image from a private ECR repo with scanning, remote state locking, and the WAF in count mode first.

## Rough cost

In eu-west-1 it's roughly **$0.12/hour** while running. The NAT gateway, ALB and WAF are the bulk of that; two 0.25 vCPU tasks are pennies. Run `terraform destroy` after the demo.
