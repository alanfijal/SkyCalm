resource "aws_scheduler_schedule_group" "weather" {
  count = var.forecast_refresh_enabled || var.discovery_window != null ? 1 : 0
  name  = "${local.prefix}-weather"
}

resource "aws_iam_role" "clock" {
  count = length(aws_scheduler_schedule_group.weather)
  name  = "${local.prefix}-clock"
  assume_role_policy = jsonencode({ Version = "2012-10-17", Statement = [{
    Effect    = "Allow", Action = "sts:AssumeRole", Principal = { Service = "scheduler.amazonaws.com" },
    Condition = { StringEquals = { "aws:SourceAccount" = var.account_id }, ArnEquals = { "aws:SourceArn" = aws_scheduler_schedule_group.weather[0].arn } }
  }] })
}
resource "aws_iam_role_policy" "clock" {
  count = length(aws_iam_role.clock)
  name  = "check-noaa"
  role  = aws_iam_role.clock[0].id
  policy = jsonencode({ Version = "2012-10-17", Statement = [
    { Effect = "Allow", Action = "lambda:InvokeFunction", Resource = aws_lambda_function.run["discover"].arn },
    { Effect = "Allow", Action = "sqs:SendMessage", Resource = aws_sqs_queue.dead["delivery"].arn }
  ] })
}
resource "aws_scheduler_schedule" "discovery" {
  count               = length(aws_iam_role.clock)
  name                = "${local.prefix}-discovery"
  group_name          = aws_scheduler_schedule_group.weather[0].name
  schedule_expression = var.discovery_window == null ? "rate(12 hours)" : "rate(15 minutes)"
  start_date          = try(var.discovery_window.start, null)
  end_date            = try(var.discovery_window.end, null)
  state               = "ENABLED"
  flexible_time_window { mode = "OFF" }
  target {
    arn      = aws_lambda_function.run["discover"].arn
    role_arn = aws_iam_role.clock[0].arn
    dead_letter_config { arn = aws_sqs_queue.dead["delivery"].arn }
    retry_policy {
      maximum_event_age_in_seconds = 300
      maximum_retry_attempts       = 1
    }
  }
  depends_on = [aws_iam_role_policy.clock, aws_lambda_function_event_invoke_config.discovery]
}
resource "aws_lambda_function_event_invoke_config" "discovery" {
  lifecycle { create_before_destroy = true }
  function_name                = aws_lambda_function.run["discover"].function_name
  maximum_event_age_in_seconds = 120
  maximum_retry_attempts       = 0
  destination_config {
    on_failure { destination = aws_sqs_queue.dead["delivery"].arn }
  }
  depends_on = [aws_iam_role_policy.function]
}
