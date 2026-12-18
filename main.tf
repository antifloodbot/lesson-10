terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.100"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.38"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

locals {
  region       = "eu-north-1"
  project      = "lesson-10"
  cluster_name = "${local.project}-eks"

  # kubectl, Helm і Terraform отримують короткоживучий токен кластера через AWS CLI
  eks_token_args = ["eks", "get-token", "--region", local.region, "--cluster-name", module.eks.cluster_name]
}

# ---------- Провайдери ----------
provider "aws" {
  region = local.region

  default_tags {
    tags = {
      Project   = local.project
      ManagedBy = "terraform"
    }
  }
}

provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = local.eks_token_args
  }
}

provider "helm" {
  kubernetes = {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = local.eks_token_args
    }
  }
}

# ---------- Інфраструктура ----------
# Підключаємо модуль S3 та DynamoDB
module "s3_backend" {
  source      = "./modules/s3-backend"
  bucket_name = "antifloodbot-terraform-state-${local.project}"
  table_name  = "terraform-locks-${local.project}"
}

# Підключаємо модуль VPC
module "vpc" {
  source             = "./modules/vpc"
  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = ["eu-north-1a", "eu-north-1b", "eu-north-1c"]
  vpc_name           = "${local.project}-vpc"

  # За цими тегами Kubernetes знаходить підмережі для балансувальників
  public_subnet_tags = {
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
    "kubernetes.io/role/elb"                      = "1"
  }
  private_subnet_tags = {
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
    "kubernetes.io/role/internal-elb"             = "1"
  }
}

# Підключаємо модуль ECR
module "ecr" {
  source       = "./modules/ecr"
  ecr_name     = "${local.project}-django"
  scan_on_push = true
}

# Підключаємо модуль EKS: ноди в приватних підмережах
module "eks" {
  source       = "./modules/eks"
  cluster_name = local.cluster_name
  subnet_ids   = module.vpc.private_subnet_ids

  instance_types = var.node_instance_types
  desired_size   = 2
  min_size       = 2
  max_size       = 3

  # Нодам потрібен готовий маршрут через NAT, інакше вони не приєднаються до кластера
  depends_on = [module.vpc]
}

# ---------- База даних: RDS або Aurora ----------
# Тип бази перемикається змінними rds_* (див. variables.tf і README.md)
module "rds" {
  source = "./modules/rds"

  name           = "${local.project}-db"
  use_aurora     = var.rds_use_aurora
  engine         = var.rds_engine
  engine_version = var.rds_engine_version
  instance_class = var.rds_instance_class
  multi_az       = var.rds_multi_az

  db_name  = "django_db"
  username = "django"

  # База лише в приватних підмережах, доступ з усієї VPC (ноди та поди EKS)
  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
  allowed_cidr_blocks = [module.vpc.vpc_cidr_block]

  parameters = var.rds_parameters

  # Навчальне середовище: зміни одразу, без фінального снапшота
  apply_immediately   = true
  skip_final_snapshot = true
}

# ---------- CI: Jenkins ----------
module "jenkins" {
  source = "./modules/jenkins"

  cluster_name       = module.eks.cluster_name
  oidc_provider_arn  = module.eks.oidc_provider_arn
  oidc_issuer        = module.eks.oidc_issuer
  region             = local.region
  ecr_repository_arn = module.ecr.repository_arn
  ecr_repository_url = module.ecr.repository_url

  app_repo_url    = var.app_repo_url
  app_repo_branch = var.app_repo_branch
  gitops_repo_url = var.gitops_repo_url
  gitops_branch   = var.gitops_branch
  github_username = var.github_username
  github_token    = var.github_token

  # Потрібні ноди та EBS CSI driver (том для Jenkins)
  depends_on = [module.eks]
}

# ---------- CD: Argo CD ----------
module "argo_cd" {
  source = "./modules/argo_cd"

  gitops_repo_url  = var.gitops_repo_url
  gitops_branch    = var.gitops_branch
  app_chart_path   = "charts/django-app"
  image_repository = module.ecr.repository_url

  # Django працює лише з PostgreSQL. Для MySQL лишається навчальний Postgres у кластері
  database = var.rds_engine == "postgres" ? {
    host     = module.rds.endpoint
    port     = module.rds.port
    name     = module.rds.db_name
    user     = module.rds.username
    password = module.rds.password
  } : null

  depends_on = [module.eks]
}
