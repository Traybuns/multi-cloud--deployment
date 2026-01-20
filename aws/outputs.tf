# AWS Outputs - Well-Architected Framework Implementation

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = aws_subnet.private[*].id
}

output "load_balancer_dns" {
  description = "DNS name of the load balancer"
  value       = aws_lb.main.dns_name
}

output "load_balancer_zone_id" {
  description = "Zone ID of the load balancer"
  value       = aws_lb.main.zone_id
}

output "database_endpoint" {
  description = "RDS instance endpoint"
  value       = aws_db_instance.main.endpoint
  sensitive   = true
}

output "database_port" {
  description = "RDS instance port"
  value       = aws_db_instance.main.port
}

output "s3_bucket_name" {
  description = "Name of the S3 bucket"
  value       = aws_s3_bucket.assets.bucket
}

output "cloudfront_domain_name" {
  description = "CloudFront distribution domain name"
  value       = aws_cloudfront_distribution.main.domain_name
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID"
  value       = aws_cloudfront_distribution.main.id
}

output "waf_web_acl_arn" {
  description = "WAF Web ACL ARN"
  value       = aws_wafv2_web_acl.main.arn
}

# Cost estimation outputs
output "estimated_monthly_cost" {
  description = "Estimated monthly cost breakdown"
  value = {
    ec2_instances = "~$15-45/month (2-6 t3.micro instances)"
    rds_database  = "~$15/month (db.t3.micro MySQL)"
    load_balancer = "~$16/month (Application Load Balancer)"
    nat_gateways  = "~$90/month (3 NAT Gateways across AZs)"
    s3_storage    = "~$1-5/month (depends on usage)"
    cloudfront    = "~$1-10/month (depends on traffic)"
    waf           = "~$1-5/month (depends on requests)"
    data_transfer = "~$5-20/month (depends on traffic)"
    total_estimate = "~$144-216/month"
  }
}

output "resource_mapping" {
  description = "Mapping of logical components to AWS resources"
  value = {
    networking = {
      vpc               = aws_vpc.main.id
      public_subnets    = aws_subnet.public[*].id
      private_subnets   = aws_subnet.private[*].id
      internet_gateway  = aws_internet_gateway.main.id
      nat_gateways     = aws_nat_gateway.main[*].id
    }
    compute = {
      launch_template     = aws_launch_template.web.id
      auto_scaling_group  = aws_autoscaling_group.web.name
      load_balancer      = aws_lb.main.arn
      target_group       = aws_lb_target_group.web.arn
    }
    storage = {
      rds_database = aws_db_instance.main.identifier
      s3_bucket    = aws_s3_bucket.assets.bucket
    }
    security = {
      web_security_group = aws_security_group.web.id
      app_security_group = aws_security_group.app.id
      db_security_group  = aws_security_group.database.id
      waf_web_acl       = aws_wafv2_web_acl.main.id
    }
    content_delivery = {
      cloudfront_distribution = aws_cloudfront_distribution.main.id
    }
    monitoring = {
      cloudwatch_log_group = aws_cloudwatch_log_group.main.name
    }
  }
}