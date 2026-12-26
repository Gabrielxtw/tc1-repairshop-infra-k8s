variable "aws_region" {
  description = "AWS Region of the cluster. AWS Academy Learner Lab only allows us-east-1 and us-west-2."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = contains(["us-east-1", "us-west-2"], var.aws_region)
    error_message = "AWS Academy Learner Lab only allows the us-east-1 and us-west-2 Regions."
  }
}

variable "datadog_api_key" {
  description = "Datadog API key (Organization Settings > API Keys). In CI it comes from the DD_API_KEY secret."
  type        = string
  sensitive   = true
}

variable "datadog_app_key" {
  description = "Datadog application key, used to manage monitors and dashboards. In CI it comes from the DD_APP_KEY secret."
  type        = string
  sensitive   = true
}

variable "datadog_site" {
  description = "Datadog site of the account. Student Developer Pack accounts are created in US5."
  type        = string
  default     = "us5.datadoghq.com"
}

variable "datadog_chart_version" {
  description = "Version of the datadog/datadog Helm chart; null installs the latest."
  type        = string
  default     = null
}

variable "service_name" {
  description = "Datadog service name of the API (label tags.datadoghq.com/service on the Deployment)."
  type        = string
  default     = "repairshop-api"
}

variable "deployment_name" {
  description = "Kubernetes Deployment of the API."
  type        = string
  default     = "dotnet-deployment"
}

variable "alert_recipients" {
  description = "E-mails notified by the monitors."
  type        = list(string)
  default     = []
}

variable "api_latency_threshold_seconds" {
  description = "p95 latency of the API, in seconds, above which the latency monitor alerts."
  type        = number
  default     = 1
}

variable "public_api_url" {
  description = "Public base URL of the API (API Gateway or Load Balancer), without a trailing slash. The uptime test is created only when it is set."
  type        = string
  default     = ""
}
