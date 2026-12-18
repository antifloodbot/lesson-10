variable "cluster_name" {
  description = "Ім'я EKS-кластера"
  type        = string
}

variable "cluster_version" {
  description = "Версія Kubernetes (null — поточна версія EKS за замовчуванням)"
  type        = string
  default     = null
}

variable "subnet_ids" {
  description = "ID підмереж для кластера і нод (щонайменше у двох AZ)"
  type        = list(string)
}

variable "instance_types" {
  description = "Типи EC2-інстансів для нод (архітектура x86_64)"
  type        = list(string)
  default     = ["t3.small"]
}

variable "desired_size" {
  description = "Бажана кількість нод"
  type        = number
  default     = 2
}

variable "min_size" {
  description = "Мінімальна кількість нод"
  type        = number
  default     = 2
}

variable "max_size" {
  description = "Максимальна кількість нод"
  type        = number
  default     = 3
}
