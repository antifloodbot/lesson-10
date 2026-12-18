variable "bucket_name" {
  description = "Ім'я S3-бакета для стейтів (глобально унікальне)"
  type        = string
}

variable "table_name" {
  description = "Ім'я DynamoDB-таблиці для блокування стейтів"
  type        = string
  default     = "terraform-locks"
}

variable "force_destroy" {
  description = "Дозволити видалення бакета разом з усіма версіями об'єктів (зручно для навчального terraform destroy)"
  type        = bool
  default     = true
}
