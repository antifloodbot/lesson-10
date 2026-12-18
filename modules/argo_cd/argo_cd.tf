# ---------- Argo CD ----------
resource "kubernetes_namespace" "argocd" {
  metadata {
    name = var.namespace
  }
}

resource "random_password" "admin" {
  length  = 24
  special = false
}

resource "helm_release" "argocd" {
  name       = "argocd"
  namespace  = kubernetes_namespace.argocd.metadata[0].name
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.chart_version
  timeout    = 600

  values = [file("${path.module}/values.yaml")]

  # Argo CD зберігає лише bcrypt-хеш пароля
  set_sensitive = [{
    name  = "configs.secret.argocdServerAdminPassword"
    value = random_password.admin.bcrypt_hash
  }]
}

# ---------- Namespace і секрети застосунку ----------
# Секрети створює Terraform, тому їх немає в Git-репозиторії, за яким стежить Argo CD
resource "kubernetes_namespace" "app" {
  metadata {
    name = var.app_name
  }
}

resource "random_password" "app" {
  for_each = toset(["DJANGO_SECRET_KEY", "POSTGRES_PASSWORD"])

  length  = 50
  special = false
}

locals {
  # Перевірка за host, а не за всім об'єктом: інакше sensitive-пароль "заразить" і параметри Application
  use_external_db = try(var.database.host, null) != null

  # Пароль зовнішньої бази замінює згенерований для Postgres у кластері
  app_secrets = merge(
    { for key, password in random_password.app : key => password.result },
    local.use_external_db ? { POSTGRES_PASSWORD = var.database.password } : {}
  )

  # Підключення до зовнішньої бази: вимикаємо Postgres у кластері і передаємо адресу в ConfigMap
  db_parameters = local.use_external_db ? {
    "postgres.enabled"     = "false"
    "config.POSTGRES_HOST" = var.database.host
    "config.POSTGRES_PORT" = tostring(var.database.port)
    "config.POSTGRES_DB"   = var.database.name
    "config.POSTGRES_USER" = var.database.user
  } : {}
}

resource "kubernetes_secret" "app" {
  metadata {
    name      = "${var.app_name}-secret"
    namespace = kubernetes_namespace.app.metadata[0].name
  }

  data = local.app_secrets
}

# ---------- Argo CD Application ----------
# Окремий чарт, бо CRD Application з'являється лише після встановлення Argo CD
resource "helm_release" "apps" {
  name      = "argocd-apps"
  namespace = kubernetes_namespace.argocd.metadata[0].name
  chart     = "${path.module}/charts"

  values = [yamlencode({
    repositories = [{
      name = "gitops"
      url  = var.gitops_repo_url
    }]
    applications = [{
      name           = var.app_name
      namespace      = kubernetes_namespace.app.metadata[0].name
      repoURL        = var.gitops_repo_url
      targetRevision = var.gitops_branch
      path           = var.app_chart_path
      parameters = merge({
        "image.repository" = var.image_repository
        "existingSecret"   = kubernetes_secret.app.metadata[0].name
      }, local.db_parameters)
    }]
  })]

  depends_on = [helm_release.argocd]
}
