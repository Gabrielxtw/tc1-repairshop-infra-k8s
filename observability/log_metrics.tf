# Business metrics derived from the API's JSON logs. The event names and fields are the
# contract in TC-1-auto-repair/TC1.RepairShop/docs/observability.md; renaming them there
# breaks these metrics. Log-based metrics only count logs received after they exist.

resource "datadog_logs_metric" "service_order_opened" {
  name = "repairshop.service_order.opened"

  compute {
    aggregation_type = "count"
  }

  filter {
    query = "service:${var.service_name} @EventName:ServiceOrderOpened"
  }

  group_by {
    path     = "env"
    tag_name = "env"
  }
}

# Seconds an order stayed in the status it just left (Diagnóstico = UnderDiagnosis,
# Execução = InProgress, Finalização = Completed).
resource "datadog_logs_metric" "service_order_time_in_status" {
  name = "repairshop.service_order.time_in_status"

  compute {
    aggregation_type = "distribution"
    path             = "@SecondsInPreviousStatus"
  }

  filter {
    query = "service:${var.service_name} @EventName:ServiceOrderStatusChanged"
  }

  group_by {
    path     = "@FromStatus"
    tag_name = "status"
  }

  group_by {
    path     = "env"
    tag_name = "env"
  }
}

resource "datadog_logs_metric" "integration_errors" {
  name = "repairshop.integration.errors"

  compute {
    aggregation_type = "count"
  }

  filter {
    query = "service:${var.service_name} @EventName:IntegrationFailed"
  }

  group_by {
    path     = "@Integration"
    tag_name = "integration"
  }

  group_by {
    path     = "env"
    tag_name = "env"
  }
}
