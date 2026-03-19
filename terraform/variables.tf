# variables.tf

variable "region" {
  default = "eu-central-1"
}

variable "vpc_cidr" {
  default = "10.0.0.0/16"
}

variable "admin_allowed_ips" {
  description = "List of IP addresses allowed to access admin services"
  type        = list(string)
}

variable "ssh_key_name" {
  description = "Name of the AWS EC2 Key Pair"
  type        = string
}

# --- Instance Types ---

variable "ami_id" {
  description = "AMI for EC2 (Amazon Linux 2023, x86_64)"
  default     = "ami-0c42fad2ea005202d"
}

variable "bastion_instance_type" {
  description = "Instance type for Bastion host"
  default     = "t3.micro"
}

variable "web_instance_type" {
  description = "Instance type for Web servers"
  default     = "t3.micro"
}

variable "elastic_instance_type" {
  description = "Instance type for Elasticsearch (needs at least 2GB RAM)"
  default     = "t3.small"
}

variable "zabbix_instance_type" {
  description = "Instance type for Zabbix server (needs at least 2GB RAM)"
  default     = "t3.small"
}

variable "kibana_instance_type" {
  description = "Instance type for Kibana (needs at least 2GB RAM)"
  default     = "t3.small"
}

variable "private_zone_name" {
  description = "Internal DNS zone name (used as FQDN suffix for all VMs)"
  default     = "ha-infra.internal"
}
