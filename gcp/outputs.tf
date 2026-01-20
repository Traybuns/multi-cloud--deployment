# GCP Outputs - Google Cloud Architecture Framework Implementation

output "network_id" {
  description = "ID of the VPC network"
  value       = google_compute_network.main.id
}

output "web_subnet_id" {
  description = "ID of the web subnet"
  value       = google_compute_subnetwork.web.id
}

output "app_subnet_id" {
  description = "ID of the app subnet"
  value       = google_compute_subnetwork.app.id
}

output "load_balancer_ip" {
  description = "External IP address of the load balancer"
  value       = google_compute_global_address.web.address
}

output "cloud_sql_connection_name" {
  description = "Cloud SQL instance connection name"
  value       = google_sql_database_instance.main.connection_name
  sensitive   = true
}

output "cloud_sql_private_ip" {
  description = "Private IP address of the Cloud SQL instance"
  value       = google_sql_database_instance.main.private_ip_address
  sensitive   = true
}

output "storage_bucket_url" {
  description = "URL of the storage bucket"
  value       = "gs://${google_storage_bucket.static_assets.name}"
}

output "storage_bucket_website_url" {
  description = "Website URL of the storage bucket"
  value       = "https://storage.googleapis.com/${google_storage_bucket.static_assets.name}"
}

output "instance_group_manager_id" {
  description = "ID of the instance group manager"
  value       = google_compute_region_instance_group_manager.web.id
}

output "backend_service_id" {
  description = "ID of the backend service"
  value       = google_compute_backend_service.web.id
}

output "secret_manager_secret_id" {
  description = "ID of the Secret Manager secret"
  value       = google_secret_manager_secret.db_password.secret_id
}

# Cost estimation outputs
output "estimated_monthly_cost" {
  description = "Estimated monthly cost breakdown"
  value = {
    compute_instances = "~$10-30/month (2-6 e2-micro instances)"
    cloud_sql        = "~$7/month (db-f1-micro)"
    load_balancer    = "~$18/month (Global Load Balancer)"
    cloud_cdn        = "~$1-10/month (depends on traffic)"
    cloud_storage    = "~$1-5/month (depends on usage)"
    cloud_nat        = "~$45/month (NAT gateway)"
    networking       = "~$5-15/month (VPC, firewall rules)"
    monitoring       = "~$1-5/month (depends on metrics volume)"
    logging          = "~$1-5/month (depends on log volume)"
    secret_manager   = "~$0.50/month (6 secret versions per secret)"
    cloud_armor      = "~$1/month (security policy)"
    total_estimate   = "~$90-139/month"
  }
}

output "resource_mapping" {
  description = "Mapping of logical components to GCP resources"
  value = {
    project_services = {
      enabled_apis = [for api in google_project_service.apis : api.service]
    }
    networking = {
      vpc_network       = google_compute_network.main.name
      web_subnet        = google_compute_subnetwork.web.name
      app_subnet        = google_compute_subnetwork.app.name
      cloud_router      = google_compute_router.main.name
      cloud_nat         = google_compute_router_nat.main.name
      firewall_rules    = {
        web      = google_compute_firewall.web.name
        app      = google_compute_firewall.app.name
        database = google_compute_firewall.database.name
        ssh      = google_compute_firewall.ssh.name
        health_check = google_compute_firewall.health_check.name
      }
    }
    compute = {
      instance_template     = google_compute_instance_template.web.name
      instance_group_manager = google_compute_region_instance_group_manager.web.name
      autoscaler           = google_compute_region_autoscaler.web.name
      health_check         = google_compute_health_check.web.name
    }
    load_balancing = {
      global_address       = google_compute_global_address.web.name
      backend_service      = google_compute_backend_service.web.name
      url_map             = google_compute_url_map.web.name
      target_proxy        = google_compute_target_http_proxy.web.name
      forwarding_rule     = google_compute_global_forwarding_rule.web.name
    }
    storage = {
      cloud_sql_instance  = google_sql_database_instance.main.name
      cloud_sql_database  = google_sql_database.main.name
      storage_bucket      = google_storage_bucket.static_assets.name
      backend_bucket      = google_compute_backend_bucket.static_assets.name
    }
    security = {
      service_account     = google_service_account.web.email
      secret_manager      = google_secret_manager_secret.db_password.secret_id
      cloud_armor_policy  = google_compute_security_policy.main.name
      private_service_connection = google_service_networking_connection.private_vpc_connection.network
    }
    monitoring = {
      notification_channel = google_monitoring_notification_channel.email.name
      alert_policy         = google_monitoring_alert_policy.high_cpu.name
      logging_metric       = google_logging_metric.error_rate.name
    }
  }
}