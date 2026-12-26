# Uptime check of the public API, every 5 minutes from one location (about 8,600 runs a month,
# inside the Student plan's 10,000 API tests). Created only once the public URL is known.
resource "datadog_synthetics_test" "health" {
  count = var.public_api_url == "" ? 0 : 1

  name      = "[tc1-repairshop] API health"
  type      = "api"
  subtype   = "http"
  status    = "live"
  locations = ["aws:us-east-2"]
  message   = "The API health check is failing. ${local.notify}"
  tags      = local.tags

  request_definition {
    method = "GET"
    url    = "${var.public_api_url}/health"
  }

  assertion {
    type     = "statusCode"
    operator = "is"
    target   = "200"
  }

  options_list {
    tick_every = 300
  }
}
