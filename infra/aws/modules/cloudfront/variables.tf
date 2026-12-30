variable "origin_domain_name" {
  type        = string
  description = "DNS endpoint of origin"
}

variable "comment" {
  type        = string
  description = "Comment for the CloudFront distribution"
  default     = "CloudFront CDN for Hybrid DR"
}

variable "tags" {
  type        = map(string)
  description = "Tags for CloudFront distribution"
  default     = {}
}
