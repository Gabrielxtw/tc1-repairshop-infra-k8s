# Datadog Agent (DaemonSet, one per node) and Cluster Agent: node and pod metrics, container
# logs, APM traces and the admission controller that injects the .NET tracer.
resource "helm_release" "datadog" {
  name             = "datadog"
  repository       = "https://helm.datadoghq.com"
  chart            = "datadog"
  version          = var.datadog_chart_version
  namespace        = "datadog"
  create_namespace = true

  values = [templatefile("${path.module}/values/datadog.yaml", {
    site         = var.datadog_site
    cluster_name = data.aws_eks_cluster.this.name
  })]

  set_sensitive = [{
    name  = "datadog.apiKey"
    value = var.datadog_api_key
  }]
}
