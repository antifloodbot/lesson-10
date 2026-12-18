locals {
  agent_service_account = "jenkins-agent"
  admin_username        = "admin"
}

# ---------- IAM-роль агента: push лише в один ECR-репозиторій ----------
resource "aws_iam_role" "agent" {
  name = "${var.cluster_name}-jenkins-agent-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = var.oidc_provider_arn }
      Condition = {
        StringEquals = {
          "${var.oidc_issuer}:aud" = "sts.amazonaws.com"
          "${var.oidc_issuer}:sub" = "system:serviceaccount:${var.namespace}:${local.agent_service_account}"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "agent_ecr" {
  name = "ecr-push"
  role = aws_iam_role.agent.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken" # не підтримує обмеження за ресурсом
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
        ]
        Resource = var.ecr_repository_arn
      },
    ]
  })
}

# ---------- Namespace і секрети ----------
resource "kubernetes_namespace" "jenkins" {
  metadata {
    name = var.namespace
  }
}

resource "random_password" "admin" {
  length  = 24
  special = false
}

resource "kubernetes_secret" "admin" {
  metadata {
    name      = "jenkins-admin"
    namespace = kubernetes_namespace.jenkins.metadata[0].name
  }

  data = {
    jenkins-admin-user     = local.admin_username
    jenkins-admin-password = random_password.admin.result
  }
}

# Доступ пайплайна до GitHub, у JCasC доступний як ${github-username} і ${github-token}
resource "kubernetes_secret" "github" {
  metadata {
    name      = "github"
    namespace = kubernetes_namespace.jenkins.metadata[0].name
  }

  data = {
    username = var.github_username
    token    = var.github_token
  }
}

# ---------- Jenkins ----------
resource "helm_release" "jenkins" {
  name       = "jenkins"
  namespace  = kubernetes_namespace.jenkins.metadata[0].name
  repository = "https://charts.jenkins.io"
  chart      = "jenkins"
  version    = var.chart_version
  timeout    = 900 # перший запуск завантажує плагіни

  values = [
    templatefile("${path.module}/values.yaml", {
      admin_secret          = kubernetes_secret.admin.metadata[0].name
      github_secret         = kubernetes_secret.github.metadata[0].name
      agent_service_account = local.agent_service_account
      agent_role_arn        = aws_iam_role.agent.arn
      region                = var.region
      ecr_repository_url    = var.ecr_repository_url
      app_repo_url          = var.app_repo_url
      app_repo_branch       = var.app_repo_branch
      gitops_repo_url       = var.gitops_repo_url
      gitops_branch         = var.gitops_branch
    })
  ]
}
