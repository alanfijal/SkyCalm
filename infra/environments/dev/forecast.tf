variable "training_image_digest" {
  description = "An approved amd64 training image digest enables the on-demand ML pipeline."
  type        = string
  default     = null
  validation {
    condition     = var.training_image_digest == null ? true : can(regex("^sha256:[a-f0-9]{64}$", var.training_image_digest))
    error_message = "Use an immutable SageMaker container digest."
  }
}
variable "lambda_image_digests" {
  description = "Immutable linux/arm64 manifests from skycalm/functions."
  type        = object({ python = string })
  validation {
    condition     = alltrue([for d in var.lambda_image_digests : can(regex("^sha256:[a-f0-9]{64}$", d))])
    error_message = "Supply the published Python Lambda manifest digest."
  }
}
variable "image_digest" {
  description = "Digest of the built linux/amd64 image in the bootstrap ECR repository."
  type        = string
  validation {
    condition     = can(regex("^sha256:[a-f0-9]{64}$", var.image_digest))
    error_message = "Pin the image by its full SHA-256 digest."
  }
}
variable "observation_window" {
  type    = object({ start = string, end = string })
  default = null
}
variable "discovery_window" {
  type    = object({ start = string, end = string })
  default = null
}
variable "forecast_refresh_enabled" {
  description = "Check NOAA every 12 hours outside an explicitly configured rehearsal window."
  type        = bool
  default     = true
}
variable "passenger_settings" {
  type = object({
    google_ready    = bool
    classroom_email = string
    login_email     = optional(string)
  })
  default = { google_ready = false, classroom_email = "" }
}
variable "enable_edge_waf" {
  description = "Opt in to the costed CloudFront WAF with a signed public-forecast origin."
  type        = bool
  default     = false
}
variable "enable_flight_lookup" {
  type    = bool
  default = false
}
module "forecast" {
  enable_flight_lookup     = var.enable_flight_lookup
  enable_edge_waf          = var.enable_edge_waf
  training_image_digest    = var.training_image_digest
  passenger_settings       = var.passenger_settings
  source                   = "../../modules/forecast"
  account_id               = var.account_id
  image_digest             = var.image_digest
  observation_window       = var.observation_window
  discovery_window         = var.discovery_window
  forecast_refresh_enabled = var.forecast_refresh_enabled
  lambda_image_digests     = var.lambda_image_digests
  web_directory            = abspath("${path.root}/../../../web/dist")
  archive_directory        = abspath("${path.root}/../../../services/forecast/data/replay")
}
output "pipeline_operator_policy" { value = module.forecast.pipeline_operator_policy }
output "website" { value = module.forecast.website }
output "api" { value = module.forecast.api }
output "grid_run_request" { value = module.forecast.grid_run_request }

output "observations_function" { value = module.forecast.observations_function }
