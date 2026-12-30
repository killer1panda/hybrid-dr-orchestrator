resource "aws_sns_topic" "dr_alerts" {
  name              = var.topic_name
  display_name      = "HybridDR"
  kms_master_key_id = "alias/aws/sns"

  tags = var.tags
}

resource "aws_sns_topic_subscription" "email_sub" {
  count     = var.notification_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.dr_alerts.arn
  protocol  = "email"
  endpoint  = var.notification_email
}
