locals {
  api       = "service:${var.service_name}"
  k8s_scope = "kube_deployment:${var.deployment_name}"
}

resource "datadog_dashboard" "repairshop" {
  title       = "TC1 RepairShop"
  description = "Service orders, API latency and errors, and Kubernetes resources. Managed by Terraform (tc1-repairshop-infra-k8s/observability)."
  layout_type = "ordered"

  template_variable {
    name     = "env"
    prefix   = "env"
    defaults = ["prod"]
  }

  # Business

  widget {
    timeseries_definition {
      title = "Ordens de serviço abertas por dia"
      request {
        q            = "sum:repairshop.service_order.opened{$env}.as_count().rollup(sum, 86400)"
        display_type = "bars"
      }
    }
  }

  widget {
    toplist_definition {
      title = "Tempo médio por status (segundos)"
      request {
        q = "avg:repairshop.service_order.time_in_status{$env} by {status}"
      }
    }
  }

  widget {
    timeseries_definition {
      title = "Erros nas integrações"
      request {
        q            = "sum:repairshop.integration.errors{$env} by {integration}.as_count()"
        display_type = "bars"
      }
    }
  }

  # API

  widget {
    timeseries_definition {
      title = "Latência da API (p95) por endpoint"
      request {
        q            = "p95:trace.aspnet_core.request{${local.api},$env} by {resource_name}"
        display_type = "line"
      }
    }
  }

  widget {
    timeseries_definition {
      title = "Requisições e erros da API"
      request {
        q            = "sum:trace.aspnet_core.request.hits{${local.api},$env}.as_count()"
        display_type = "bars"
      }
      request {
        q            = "sum:trace.aspnet_core.request.errors{${local.api},$env}.as_count()"
        display_type = "bars"
      }
    }
  }

  # Kubernetes

  widget {
    timeseries_definition {
      title = "CPU por pod da API"
      request {
        q            = "avg:kubernetes.cpu.usage.total{${local.k8s_scope}} by {pod_name}"
        display_type = "line"
      }
    }
  }

  widget {
    timeseries_definition {
      title = "Memória por pod da API"
      request {
        q            = "avg:kubernetes.memory.usage{${local.k8s_scope}} by {pod_name}"
        display_type = "line"
      }
    }
  }

  widget {
    timeseries_definition {
      title = "Réplicas da API (HPA)"
      request {
        q            = "max:kubernetes_state.deployment.replicas_available{${local.k8s_scope}}"
        display_type = "line"
      }
      request {
        q            = "max:kubernetes_state.deployment.replicas_desired{${local.k8s_scope}}"
        display_type = "line"
      }
    }
  }

  # Health

  widget {
    manage_status_definition {
      title          = "Monitores e uptime"
      query          = "tag:project:tc1-repairshop"
      summary_type   = "monitors"
      display_format = "countsAndList"
    }
  }
}
