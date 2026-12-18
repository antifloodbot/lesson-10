variable "namespace" {
  description = "Namespace для Argo CD"
  type        = string
  default     = "argocd"
}

variable "chart_version" {
  description = "Версія Helm-чарта argo/argo-cd"
  type        = string
  default     = "10.20.12"
}

variable "gitops_repo_url" {
  description = "Репозиторій з Helm-чартом застосунку"
  type        = string
}

variable "gitops_branch" {
  description = "Гілка, за якою стежить Argo CD"
  type        = string
}

variable "app_name" {
  description = "Ім'я Argo CD Application, Helm-релізу і namespace застосунку"
  type        = string
  default     = "django-app"
}

variable "app_chart_path" {
  description = "Шлях до Helm-чарта застосунку в репозиторії"
  type        = string
}

variable "image_repository" {
  description = "URL ECR-репозиторію з образом застосунку"
  type        = string
}

variable "database" {
  description = "Зовнішня PostgreSQL (наприклад, з модуля rds). null: навчальний Postgres у кластері з чарта"
  type = object({
    host     = string
    port     = number
    name     = string
    user     = string
    password = string
  })
  default = null
}
