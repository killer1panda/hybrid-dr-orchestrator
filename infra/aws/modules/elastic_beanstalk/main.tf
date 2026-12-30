resource "aws_elastic_beanstalk_application" "app" {
  name        = var.application_name
  description = "Hybrid DR Web Application Replica"

  tags = var.tags
}

resource "aws_elastic_beanstalk_environment" "env" {
  name                = var.environment_name
  application         = aws_elastic_beanstalk_application.app.name
  solution_stack_name = var.solution_stack_name

  setting {
    namespace = "aws:autoscaling:launchconfiguration"
    name      = "InstanceType"
    value     = var.instance_type
  }

  setting {
    namespace = "aws:elasticbeanstalk:application:environment"
    name      = "PROJECT_NAME"
    value     = "hybrid-dr-orchestrator"
  }

  tags = var.tags
}
