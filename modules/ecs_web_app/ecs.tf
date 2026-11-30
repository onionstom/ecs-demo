resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${var.name}"
  retention_in_days = var.log_retention_days
}

resource "aws_ecs_cluster" "this" {
  name = "${var.name}-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

# The stock nginx alpine image (busybox wget/sed/awk are guaranteed), with a startup script that writes a page identifying which task
# served the request (task ID, AZ, private IP). Refresh the page and you'll see the ALB
# round-robin between tasks; the background colour is derived from the task ID.
locals {
  startup_script = <<-EOT
    set -e
    META=$(wget -qO- -T 2 "$${ECS_CONTAINER_METADATA_URI_V4}/task" 2>/dev/null || true)
    TASK_ID=$(echo "$META" | sed -n 's/.*"TaskARN":"[^"]*\/\([^"]*\)".*/\1/p')
    AZ=$(echo "$META" | sed -n 's/.*"AvailabilityZone":"\([^"]*\)".*/\1/p')
    IP=$(hostname -i 2>/dev/null | awk '{print $1}')
    TASK_ID=$${TASK_ID:-unknown}
    AZ=$${AZ:-unknown}
    COLOUR=$(echo "$TASK_ID" | tr -cd '0-9a-f' | cut -c1-6)
    [ $(echo -n "$COLOUR" | wc -c) -eq 6 ] || COLOUR=4a6fa5
    printf 'task=%s az=%s ip=%s\n' "$TASK_ID" "$AZ" "$IP" > /usr/share/nginx/html/whoami.txt
    cat > /usr/share/nginx/html/index.html <<HTML
    <!doctype html>
    <html><head><meta charset="utf-8"><title>${var.name}</title>
    <style>
      body{font-family:system-ui,sans-serif;margin:0;min-height:100vh;display:grid;place-items:center;background:#111;color:#eee}
      .card{background:#1d1d1d;border-radius:12px;padding:2rem 2.5rem;border-top:10px solid #$COLOUR;box-shadow:0 8px 30px rgba(0,0,0,.5)}
      h1{margin:0 0 1rem}td{padding:.25rem 1rem .25rem 0}td:first-child{color:#999}code{color:#fff}
    </style></head>
    <body><div class="card">
      <h1>${var.name}</h1>
      <p>Served by ECS Fargate behind an ALB${var.enable_waf ? " + WAF" : ""}</p>
      <table>
        <tr><td>Task ID</td><td><code>$TASK_ID</code></td></tr>
        <tr><td>AZ</td><td><code>$AZ</code></td></tr>
        <tr><td>Private IP</td><td><code>$IP</code></td></tr>
      </table>
      <p style="color:#999">Refresh to see the load balancer switch tasks.</p>
    </div></body></html>
    HTML
    exec nginx -g 'daemon off;'
  EOT
}

resource "aws_ecs_task_definition" "app" {
  family                   = var.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([
    {
      name       = "app"
      image      = var.container_image
      essential  = true
      entryPoint = ["/bin/sh", "-c"]
      command    = [local.startup_script]

      portMappings = [
        {
          containerPort = var.container_port
          protocol      = "tcp"
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.app.name
          awslogs-region        = data.aws_region.current.region
          awslogs-stream-prefix = "app"
        }
      }

      # Container-level health check, separate from the ALB one - ECS replaces the task if this fails.
      healthCheck = {
        command     = ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1:${var.container_port}/whoami.txt || exit 1"]
        interval    = 15
        timeout     = 5
        retries     = 3
        startPeriod = 10
      }
    }
  ])
}

resource "aws_ecs_service" "app" {
  name                   = var.name
  cluster                = aws_ecs_cluster.this.id
  task_definition        = aws_ecs_task_definition.app.arn
  desired_count          = var.desired_count
  launch_type            = "FARGATE"
  platform_version       = "LATEST"
  enable_execute_command = true
  propagate_tags         = "SERVICE"

  health_check_grace_period_seconds  = 30
  deployment_minimum_healthy_percent = 50
  deployment_maximum_percent         = 200

  # Spread tasks across AZs (Fargate does this by default; stated explicitly for the demo).
  network_configuration {
    subnets          = aws_subnet.private[*].id
    security_groups  = [aws_security_group.tasks.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.app.arn
    container_name   = "app"
    container_port   = var.container_port
  }

  # A bad deploy that never goes healthy is rolled back automatically.
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # Autoscaling owns desired_count once the service exists.
  lifecycle {
    ignore_changes = [desired_count]
  }

  # Tasks need the listener (to register) and the NAT route (to pull the image) before they start.
  depends_on = [
    aws_lb_listener.http,
    aws_lb_listener.https,
    aws_route.private_nat,
    aws_iam_role_policy_attachment.execution,
  ]
}
