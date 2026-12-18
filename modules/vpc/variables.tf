variable "vpc_cidr_block" {
  description = "CIDR-блок VPC"
  type        = string
}

variable "public_subnets" {
  description = "CIDR-блоки публічних підмереж"
  type        = list(string)
}

variable "private_subnets" {
  description = "CIDR-блоки приватних підмереж"
  type        = list(string)
}

variable "availability_zones" {
  description = "Зони доступності для підмереж (по одній на підмережу)"
  type        = list(string)
}

variable "vpc_name" {
  description = "Ім'я VPC (використовується як префікс у тегах)"
  type        = string
}

variable "public_subnet_tags" {
  description = "Додаткові теги публічних підмереж"
  type        = map(string)
  default     = {}
}

variable "private_subnet_tags" {
  description = "Додаткові теги приватних підмереж"
  type        = map(string)
  default     = {}
}
