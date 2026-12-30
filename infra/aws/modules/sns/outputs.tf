output "topic_arn" {
  description = "ARN of the SNS topic"
  value       = aws_sns_topic.dr_alerts.arn
}

output "topic_id" {
  description = "ID of the SNS topic"
  value       = aws_sns_topic.dr_alerts.id
}
