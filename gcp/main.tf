# Google Cloud Architecture Framework Implementation
# Following 6 pillars: Operational Excellence, Security/Privacy/Compliance, Reliability,
# Cost Optimization, Performance Optimization, Sustainability

terraform {
  required_version = ">= 1.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.gcp_region
  zone    = var.gcp_zone

  default_labels = {
    environment = var.environment
    project     = var.project_name
    managed_by  = "terraform"
    framework   = "well-architected"
    cost_center = var.cost_center
    owner       = var.owner
  }
}

# Enable required APIs - Operational Excellence
resource "google_project_service" "apis" {
  for_each = toset([
    "compute.googleapis.com",
    "sql-component.googleapis.com",
    "sqladmin.googleapis.com",
    "storage-component.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "secretmanager.googleapis.com",
    "cloudbuild.googleapis.com"
  ])

  project = var.project_id
  service = each.value

  disable_dependent_services = false
  disable_on_destroy         = false
}

# VPC Network - Security & Reliability
resource "google_compute_network" "main" {
  name                    = "${var.project_name}-vpc"
  auto_create_subnetworks = false
  mtu                    = 1460

  depends_on = [google_project_service.apis]
}

# Subnets - Multi-tier architecture for Security
resource "google_compute_subnetwork" "web" {
  name          = "${var.project_name}-web-subnet"
  ip_cidr_range = var.web_subnet_cidr
  region        = var.gcp_region
  network       = google_compute_network.main.id

  secondary_ip_range {
    range_name    = "web-pod-range"
    ip_cidr_range = "192.168.0.0/18"
  }

  secondary_ip_range {
    range_name    = "web-svc-range"
    ip_cidr_range = "192.168.64.0/18"
  }
}

resource "google_compute_subnetwork" "app" {
  name          = "${var.project_name}-app-subnet"
  ip_cidr_range = var.app_subnet_cidr
  region        = var.gcp_region
  network       = google_compute_network.main.id

  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "app-pod-range"
    ip_cidr_range = "192.168.128.0/18"
  }

  secondary_ip_range {
    range_name    = "app-svc-range"
    ip_cidr_range = "192.168.192.0/18"
  }
}

# Cloud Router and NAT - Reliability & Security
resource "google_compute_router" "main" {
  name    = "${var.project_name}-router"
  region  = var.gcp_region
  network = google_compute_network.main.id
}

resource "google_compute_router_nat" "main" {
  name   = "${var.project_name}-nat"
  router = google_compute_router.main.name
  region = var.gcp_region

  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# Firewall Rules - Security Pillar
resource "google_compute_firewall" "web" {
  name    = "${var.project_name}-allow-web"
  network = google_compute_network.main.name

  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["web-server"]
}

resource "google_compute_firewall" "app" {
  name    = "${var.project_name}-allow-app"
  network = google_compute_network.main.name

  allow {
    protocol = "tcp"
    ports    = ["8080"]
  }

  source_tags = ["web-server"]
  target_tags = ["app-server"]
}

resource "google_compute_firewall" "database" {
  name    = "${var.project_name}-allow-db"
  network = google_compute_network.main.name

  allow {
    protocol = "tcp"
    ports    = ["3306"]
  }

  source_tags = ["app-server"]
  target_tags = ["database-server"]
}

resource "google_compute_firewall" "ssh" {
  name    = "${var.project_name}-allow-ssh"
  network = google_compute_network.main.name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["35.235.240.0/20"] # Google Cloud IAP range
  target_tags   = ["ssh-enabled"]
}

resource "google_compute_firewall" "health_check" {
  name    = "${var.project_name}-allow-health-check"
  network = google_compute_network.main.name

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }

  source_ranges = ["130.211.0.0/22", "35.191.0.0/16"]
  target_tags   = ["web-server"]
}

# Instance Template - Performance & Cost Optimization
resource "google_compute_instance_template" "web" {
  name_prefix  = "${var.project_name}-web-template-"
  machine_type = var.machine_type
  region       = var.gcp_region

  tags = ["web-server", "ssh-enabled"]

  disk {
    source_image = var.source_image
    auto_delete  = true
    boot         = true
    disk_type    = "pd-ssd"
    disk_size_gb = 20
  }

  network_interface {
    subnetwork = google_compute_subnetwork.web.id
    # No external IP - instances will use NAT for outbound traffic
  }

  service_account {
    email  = google_service_account.web.email
    scopes = ["cloud-platform"]
  }

  metadata_startup_script = <<-EOF
    #!/bin/bash
    apt-get update
    apt-get install -y nginx
    systemctl start nginx
    systemctl enable nginx
    echo "<h1>Hello from ${var.project_name} - GCP</h1>" > /var/www/html/index.html

    # Install Cloud Logging agent
    curl -sSO https://dl.google.com/cloudagents/add-google-cloud-ops-agent-repo.sh
    sudo bash add-google-cloud-ops-agent-repo.sh --also-install
  EOF

  lifecycle {
    create_before_destroy = true
  }
}

# Service Account for instances - Security Pillar
resource "google_service_account" "web" {
  account_id   = "${var.project_name}-web-sa"
  display_name = "Service Account for Web Instances"
}

resource "google_project_iam_member" "web_logging" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.web.email}"
}

resource "google_project_iam_member" "web_monitoring" {
  project = var.project_id
  role    = "roles/monitoring.metricWriter"
  member  = "serviceAccount:${google_service_account.web.email}"
}

# Managed Instance Group - Reliability & Performance
resource "google_compute_region_instance_group_manager" "web" {
  name   = "${var.project_name}-web-igm"
  region = var.gcp_region

  base_instance_name = "${var.project_name}-web"
  target_size        = var.min_replicas

  version {
    instance_template = google_compute_instance_template.web.id
    name              = "primary"
  }

  named_port {
    name = "http"
    port = 80
  }

  auto_healing_policies {
    health_check      = google_compute_health_check.web.id
    initial_delay_sec = 300
  }

  update_policy {
    type                         = "PROACTIVE"
    instance_redistribution_type = "PROACTIVE"
    minimal_action               = "REPLACE"
    max_surge_fixed              = 3
    max_unavailable_fixed        = 0
  }
}

# Health Check
resource "google_compute_health_check" "web" {
  name = "${var.project_name}-web-health-check"

  timeout_sec        = 5
  check_interval_sec = 10

  http_health_check {
    port         = "80"
    request_path = "/"
  }
}

# Autoscaler - Performance Optimization
resource "google_compute_region_autoscaler" "web" {
  name   = "${var.project_name}-web-autoscaler"
  region = var.gcp_region
  target = google_compute_region_instance_group_manager.web.id

  autoscaling_policy {
    max_replicas    = var.max_replicas
    min_replicas    = var.min_replicas
    cooldown_period = 60

    cpu_utilization {
      target = 0.7
    }

    load_balancing_utilization {
      target = 0.8
    }
  }
}

# Global External Application Load Balancer - Performance & Reliability
resource "google_compute_global_address" "web" {
  name = "${var.project_name}-web-ip"
}

resource "google_compute_backend_service" "web" {
  name                  = "${var.project_name}-web-backend"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL"
  timeout_sec           = 10
  enable_cdn            = true

  backend {
    group           = google_compute_region_instance_group_manager.web.instance_group
    balancing_mode  = "UTILIZATION"
    capacity_scaler = 1.0
  }

  health_checks = [google_compute_health_check.web.id]

  cdn_policy {
    cache_mode                   = "CACHE_ALL_STATIC"
    default_ttl                  = 3600
    max_ttl                      = 86400
    negative_caching             = true
    serve_while_stale           = 86400
    signed_url_cache_max_age_sec = 7200
  }
}

resource "google_compute_url_map" "web" {
  name            = "${var.project_name}-web-url-map"
  default_service = google_compute_backend_service.web.id
}

resource "google_compute_target_http_proxy" "web" {
  name    = "${var.project_name}-web-target-proxy"
  url_map = google_compute_url_map.web.id
}

resource "google_compute_global_forwarding_rule" "web" {
  name       = "${var.project_name}-web-forwarding-rule"
  target     = google_compute_target_http_proxy.web.id
  port_range = "80"
  ip_address = google_compute_global_address.web.id
}

# Cloud SQL - Reliability & Security
resource "google_sql_database_instance" "main" {
  name             = "${var.project_name}-db-instance"
  database_version = "MYSQL_8_0"
  region           = var.gcp_region

  settings {
    tier                        = var.db_tier
    availability_type          = "REGIONAL"
    disk_size                  = 20
    disk_type                  = "PD_SSD"
    disk_autoresize            = true
    disk_autoresize_limit      = 100

    backup_configuration {
      enabled                        = true
      start_time                     = "03:00"
      point_in_time_recovery_enabled = true
      backup_retention_settings {
        retained_backups = 7
      }
    }

    maintenance_window {
      day          = 7
      hour         = 4
      update_track = "stable"
    }

    database_flags {
      name  = "slow_query_log"
      value = "on"
    }

    ip_configuration {
      ipv4_enabled    = false
      private_network = google_compute_network.main.id
      require_ssl     = true
    }

    insights_config {
      query_insights_enabled  = true
      query_plans_per_minute  = 5
      query_string_length     = 1024
      record_application_tags = false
      record_client_address   = false
    }
  }

  depends_on = [google_service_networking_connection.private_vpc_connection]

  deletion_protection = var.deletion_protection
}

# Private Service Connection for Cloud SQL
resource "google_compute_global_address" "private_ip_address" {
  name          = "${var.project_name}-private-ip-address"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  prefix_length = 16
  network       = google_compute_network.main.id
}

resource "google_service_networking_connection" "private_vpc_connection" {
  network                 = google_compute_network.main.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_ip_address.name]
}

# Cloud SQL Database
resource "google_sql_database" "main" {
  name     = var.database_name
  instance = google_sql_database_instance.main.name
}

resource "google_sql_user" "main" {
  name     = var.db_user
  instance = google_sql_database_instance.main.name
  password = var.db_password
}

# Cloud Storage Bucket - Cost Optimization & Performance
resource "google_storage_bucket" "static_assets" {
  name          = "${var.project_name}-static-assets-${random_id.bucket_suffix.hex}"
  location      = var.gcp_region
  force_destroy = true

  uniform_bucket_level_access = true

  website {
    main_page_suffix = "index.html"
    not_found_page   = "404.html"
  }

  cors {
    origin          = ["*"]
    method          = ["GET", "HEAD"]
    response_header = ["*"]
    max_age_seconds = 3600
  }

  lifecycle_rule {
    condition {
      age = 30
    }
    action {
      type          = "SetStorageClass"
      storage_class = "NEARLINE"
    }
  }

  lifecycle_rule {
    condition {
      age = 365
    }
    action {
      type          = "SetStorageClass"
      storage_class = "COLDLINE"
    }
  }
}

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# Make bucket publicly readable
resource "google_storage_bucket_iam_member" "public_read" {
  bucket = google_storage_bucket.static_assets.name
  role   = "roles/storage.objectViewer"
  member = "allUsers"
}

# Cloud CDN - Performance Optimization
resource "google_compute_backend_bucket" "static_assets" {
  name        = "${var.project_name}-static-backend"
  description = "Backend bucket for static assets"
  bucket_name = google_storage_bucket.static_assets.name
  enable_cdn  = true

  cdn_policy {
    cache_mode                   = "CACHE_ALL_STATIC"
    default_ttl                  = 3600
    max_ttl                      = 86400
    negative_caching             = true
    serve_while_stale           = 86400
    signed_url_cache_max_age_sec = 7200
  }
}

# Secret Manager - Security Pillar
resource "google_secret_manager_secret" "db_password" {
  secret_id = "${var.project_name}-db-password"

  replication {
    auto {}
  }
}

resource "google_secret_manager_secret_version" "db_password" {
  secret      = google_secret_manager_secret.db_password.id
  secret_data = var.db_password
}

# Cloud Monitoring - Operational Excellence
resource "google_monitoring_notification_channel" "email" {
  display_name = "Email Notification Channel"
  type         = "email"
  labels = {
    email_address = var.notification_email
  }
}

resource "google_monitoring_alert_policy" "high_cpu" {
  display_name = "${var.project_name} - High CPU Usage"
  combiner     = "OR"

  conditions {
    display_name = "VM Instance - CPU utilization"

    condition_threshold {
      filter          = "resource.type=\"gce_instance\""
      comparison      = "COMPARISON_GT"
      threshold_value = 0.8
      duration        = "300s"

      aggregations {
        alignment_period     = "300s"
        per_series_aligner   = "ALIGN_MEAN"
        cross_series_reducer = "REDUCE_MEAN"
        group_by_fields      = ["resource.label.instance_id"]
      }
    }
  }

  notification_channels = [google_monitoring_notification_channel.email.id]

  alert_strategy {
    auto_close = "1800s"
  }
}

# Cloud Logging - Operational Excellence
resource "google_logging_metric" "error_rate" {
  name   = "${var.project_name}_error_rate"
  filter = "resource.type=\"gce_instance\" AND severity=\"ERROR\""

  metric_descriptor {
    metric_kind = "GAUGE"
    value_type  = "DOUBLE"
  }

  value_extractor = "EXTRACT(jsonPayload.response_time)"
}

# Cloud Armor Security Policy - Security Pillar
resource "google_compute_security_policy" "main" {
  name = "${var.project_name}-security-policy"

  rule {
    action   = "deny(403)"
    priority = "1000"
    match {
      config {
        src_ip_ranges = var.blocked_ip_ranges
      }
    }
    description = "Deny traffic from blocked IP ranges"
  }

  rule {
    action   = "rate_based_ban"
    priority = "2000"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    rate_limit_options {
      conform_action = "allow"
      exceed_action  = "deny(429)"
      enforce_on_key = "IP"
      rate_limit_threshold {
        count        = 100
        interval_sec = 60
      }
      ban_duration_sec = 600
    }
    description = "Rate limit rule"
  }

  rule {
    action   = "allow"
    priority = "2147483647"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    description = "Default allow rule"
  }
}