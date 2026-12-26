output "dashboard_url" {
  description = "Datadog dashboard of the project."
  value       = "https://${var.datadog_site}${datadog_dashboard.repairshop.url}"
}

output "monitor_ids" {
  description = "IDs of the Datadog monitors."
  value = {
    api_latency                     = datadog_monitor.api_latency.id
    service_order_errors            = datadog_monitor.service_order_errors.id
    service_order_processing_failed = datadog_monitor.service_order_processing_failed.id
    integration_failed              = datadog_monitor.integration_failed.id
    pods_unavailable                = datadog_monitor.pods_unavailable.id
  }
}
