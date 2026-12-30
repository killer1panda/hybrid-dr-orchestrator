output "application_name" {
  description = "Application name"
  value       = aws_elastic_beanstalk_application.app.name
}

output "environment_name" {
  description = "Environment name"
  value       = aws_elastic_beanstalk_environment.env.name
}

output "cname" {
  description = "CNAME endpoint"
  value       = aws_elastic_beanstalk_environment.env.cname
}
