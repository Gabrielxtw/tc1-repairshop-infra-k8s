locals {
  notify = join(" ", [for email in var.alert_recipients : "@${email}"])
  tags   = ["project:tc1-repairshop", "service:${var.service_name}"]
}

resource "datadog_monitor" "api_latency" {
  name    = "[tc1-repairshop] API p95 latency above ${var.api_latency_threshold_seconds}s"
  type    = "query alert"
  query   = "percentile(last_10m):p95:trace.aspnet_core.request{service:${var.service_name},env:prod} > ${var.api_latency_threshold_seconds}"
  message = "API p95 latency in prod is above ${var.api_latency_threshold_seconds}s. Check the APM service page and the pods' CPU and memory. ${local.notify}"

  monitor_thresholds {
    critical = var.api_latency_threshold_seconds
  }

  notify_no_data = false
  tags           = local.tags
}

resource "datadog_monitor" "service_order_errors" {
  name    = "[tc1-repairshop] 5xx errors on service order endpoints"
  type    = "query alert"
  query   = "sum(last_5m):sum:trace.aspnet_core.request.errors{service:${var.service_name},env:prod,resource_name:*serviceorders*}.as_count() > 5"
  message = "More than 5 server errors on the service order endpoints in 5 minutes. ${local.notify}"

  monitor_thresholds {
    critical = 5
  }

  notify_no_data = false
  tags           = local.tags
}

# Failures that the API catches and logs (use cases and domain event handlers).
resource "datadog_monitor" "service_order_processing_failed" {
  name    = "[tc1-repairshop] Service order processing failed"
  type    = "log alert"
  query   = "logs(\"service:${var.service_name} env:prod @EventName:ServiceOrderProcessingFailed\").index(\"*\").rollup(\"count\").last(\"5m\") > 0"
  message = "A service order failed to process: {{log.attributes.Operation}} on order {{log.attributes.ServiceOrderId}}. ${local.notify}"

  monitor_thresholds {
    critical = 0
  }

  enable_logs_sample = true
  tags               = local.tags
}

resource "datadog_monitor" "integration_failed" {
  name    = "[tc1-repairshop] External integration failed"
  type    = "log alert"
  query   = "logs(\"service:${var.service_name} env:prod @EventName:IntegrationFailed\").index(\"*\").rollup(\"count\").last(\"5m\") > 0"
  message = "An external integration ({{log.attributes.Integration}}) failed. ${local.notify}"

  monitor_thresholds {
    critical = 0
  }

  enable_logs_sample = true
  tags               = local.tags
}

resource "datadog_monitor" "pods_unavailable" {
  name    = "[tc1-repairshop] API pods unavailable"
  type    = "query alert"
  query   = "max(last_5m):max:kubernetes_state.deployment.replicas_unavailable{kube_deployment:${var.deployment_name}} > 0"
  message = "The ${var.deployment_name} Deployment has unavailable replicas (failing health checks, crashes or no room on the nodes). ${local.notify}"

  monitor_thresholds {
    critical = 0
  }

  notify_no_data = false
  tags           = local.tags
}
