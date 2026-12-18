variable "namespace" {
  description = "Namespace для Jenkins і його агентів"
  type        = string
  default     = "jenkins"
}

variable "chart_version" {
  description = "Версія Helm-чарта jenkins/jenkins"
  type        = string
  default     = "5.15.11"
}

# ---------- AWS ----------
variable "cluster_name" {
  description = "Ім'я EKS-кластера (префікс IAM-ролі)"
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN OIDC-провайдера кластера"
  type        = string
}

variable "oidc_issuer" {
  description = "Адреса OIDC-провайдера без https://"
  type        = string
}

variable "region" {
  description = "Регіон AWS"
  type        = string
}

variable "ecr_repository_arn" {
  description = "ARN ECR-репозиторію, куди агент пушить образ"
  type        = string
}

variable "ecr_repository_url" {
  description = "URL ECR-репозиторію"
  type        = string
}

# ---------- Git ----------
variable "app_repo_url" {
  description = "Репозиторій з кодом застосунку і Dockerfile"
  type        = string
}

variable "app_repo_branch" {
  description = "Гілка репозиторію із застосунком"
  type        = string
}

variable "gitops_repo_url" {
  description = "Репозиторій з Jenkinsfile і Helm-чартом"
  type        = string
}

variable "gitops_branch" {
  description = "Гілка, в яку пайплайн пушить новий тег"
  type        = string
}

variable "github_username" {
  description = "Користувач GitHub"
  type        = string
}

variable "github_token" {
  description = "Токен GitHub з правом запису в gitops_repo_url"
  type        = string
  sensitive   = true
}
