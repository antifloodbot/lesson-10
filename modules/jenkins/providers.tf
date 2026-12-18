# Самі провайдери налаштовані в кореневому main.tf: модуль з власним блоком provider
# не можна використовувати з depends_on і коректно видалити
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    helm = {
      source  = "hashicorp/helm"
      version = ">= 3.0"
    }
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
    random = {
      source = "hashicorp/random"
    }
  }
}
