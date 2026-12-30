variable "topic_name" {
  type        = string
  description = "Name of the SNS topic"
  default     = "hybrid-dr-alerts"
}

variable "notification_email" {
  type        = string
  description = "Optional email subscriber address"
  default     = "Saharsh.119028@stu.upes.ac.in"
}

variable "tags" {
  type        = map(string)
  description = "Tags to attach to resources"
  default     = {}
}
