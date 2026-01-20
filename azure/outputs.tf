# Azure Outputs - Well-Architected Framework Implementation

output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "virtual_network_id" {
  description = "ID of the virtual network"
  value       = azurerm_virtual_network.main.id
}

output "web_subnet_id" {
  description = "ID of the web subnet"
  value       = azurerm_subnet.web.id
}

output "app_subnet_id" {
  description = "ID of the app subnet"
  value       = azurerm_subnet.app.id
}

output "database_subnet_id" {
  description = "ID of the database subnet"
  value       = azurerm_subnet.database.id
}

output "load_balancer_public_ip" {
  description = "Public IP address of the load balancer"
  value       = azurerm_public_ip.main.ip_address
}

output "mysql_server_fqdn" {
  description = "FQDN of the MySQL server"
  value       = azurerm_mysql_flexible_server.main.fqdn
  sensitive   = true
}

output "storage_account_primary_web_endpoint" {
  description = "Primary web endpoint of the storage account"
  value       = azurerm_storage_account.main.primary_web_endpoint
}

output "cdn_endpoint_hostname" {
  description = "Hostname of the CDN endpoint"
  value       = azurerm_cdn_endpoint.main.fqdn
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

output "application_insights_instrumentation_key" {
  description = "Application Insights instrumentation key"
  value       = azurerm_application_insights.main.instrumentation_key
  sensitive   = true
}

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.id
}

# Cost estimation outputs
output "estimated_monthly_cost" {
  description = "Estimated monthly cost breakdown"
  value = {
    vm_scale_set     = "~$30-75/month (1-5 Standard_B1s instances)"
    mysql_server     = "~$25/month (B_Standard_B1ms)"
    load_balancer    = "~$18/month (Standard Load Balancer)"
    storage_account  = "~$2-10/month (depends on usage)"
    cdn_profile      = "~$5-20/month (depends on traffic)"
    key_vault        = "~$1-3/month (operations-based)"
    log_analytics    = "~$5-15/month (depends on ingestion)"
    app_insights     = "~$2-8/month (depends on telemetry)"
    waf_policy       = "~$5/month"
    networking       = "~$5-15/month (VNet, NSGs, bandwidth)"
    total_estimate   = "~$98-170/month"
  }
}

output "resource_mapping" {
  description = "Mapping of logical components to Azure resources"
  value = {
    resource_management = {
      resource_group = azurerm_resource_group.main.name
    }
    networking = {
      virtual_network    = azurerm_virtual_network.main.id
      web_subnet        = azurerm_subnet.web.id
      app_subnet        = azurerm_subnet.app.id
      database_subnet   = azurerm_subnet.database.id
      web_nsg          = azurerm_network_security_group.web.id
      app_nsg          = azurerm_network_security_group.app.id
      database_nsg     = azurerm_network_security_group.database.id
    }
    compute = {
      vm_scale_set        = azurerm_linux_virtual_machine_scale_set.main.name
      autoscale_setting   = azurerm_monitor_autoscale_setting.main.name
      load_balancer      = azurerm_lb.main.name
      backend_pool       = azurerm_lb_backend_address_pool.main.name
    }
    storage = {
      mysql_server       = azurerm_mysql_flexible_server.main.name
      mysql_database     = azurerm_mysql_flexible_database.main.name
      storage_account    = azurerm_storage_account.main.name
    }
    security = {
      key_vault         = azurerm_key_vault.main.name
      waf_policy        = azurerm_web_application_firewall_policy.main.name
      private_dns_zone  = azurerm_private_dns_zone.main.name
    }
    content_delivery = {
      cdn_profile   = azurerm_cdn_profile.main.name
      cdn_endpoint  = azurerm_cdn_endpoint.main.name
    }
    monitoring = {
      log_analytics_workspace = azurerm_log_analytics_workspace.main.name
      application_insights    = azurerm_application_insights.main.name
    }
  }
}