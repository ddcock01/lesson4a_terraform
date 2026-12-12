variable "aws_region" {
  type = string
}

variable "expected_account_id" {
  type = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.expected_account_id))
    error_message = "Enter your authorized 12-digit training account ID."
  }
}

variable "student_name" {
  description = "Student identification tag"
  type        = string
}

variable "environment" {
  description = "Environment tag"
  type        = string
}

variable "network_prefix" {
  description = "First two IPv4 octets"
  type        = string
}

variable "availability_zones" {
  description = "Three ordered availability zones"
  type        = list(string)
}

variable "public_subnet_numbers" {
  description = "Public subnet third octets"
  type        = list(number)
}

variable "private1_subnet_numbers" {
  description = "Application subnet third octets"
  type        = list(number)
}

variable "private2_subnet_numbers" {
  description = "Database subnet third octets"
  type        = list(number)
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
}

variable "balerica_ami_id" {
  description = "Personal Balerica Bank AMI ID"
  type        = string
}

variable "key_name" {
  description = "Existing EC2 key pair name"
  type        = string
}

variable "allowed_client_cidr" {
  description = "Student public IPv4 CIDR"
  type        = string
}

variable "application_port" {
  description = "Application listening port"
  type        = number
}

variable "state_bucket_prefix" {
  description = "Remote state bucket naming prefix"
  type        = string
}

variable "state_key" {
  description = "Remote state object key"
  type        = string
}