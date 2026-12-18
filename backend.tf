# Бекенд для зберігання стейту в S3 з блокуванням через DynamoDB.
# ВАЖЛИВО: бакет і таблиця мають існувати ДО `terraform init` з цим бекендом.
# Перший запуск див. у README.md, розділ «Створення ресурсів».
terraform {
  backend "s3" {
    bucket         = "antifloodbot-terraform-state-lesson-10"
    key            = "lesson-10/terraform.tfstate"
    region         = "eu-north-1"
    dynamodb_table = "terraform-locks-lesson-10"
    encrypt        = true
  }
}
