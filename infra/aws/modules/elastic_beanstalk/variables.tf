variable "application_name" {
  type        = string
  description = "Elastic Beanstalk Application name"
  default     = "hybrid-dr-orchestrator"
}

variable "environment_name" {
  type        = string
  description = "Elastic Beanstalk Environment name"
  default     = "hybrid-dr-app-env"
}

variable "solution_stack_name" {
  type        = string
  description = "Solution stack for Docker"
  default     = "64bit Amazon Linux 2023 v4.0.2 running Docker"
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type"
  default     = "t3.small"
}

variable "tags" {
  type        = map(string)
  description = "Tags"
  default     = {}
}
