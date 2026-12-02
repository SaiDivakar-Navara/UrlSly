# ---------------------------------------------------------------------------
# Package the Python code into zip files (done locally by Terraform)
# ---------------------------------------------------------------------------
data "archive_file" "create_url" {
  type        = "zip"
  source_file  = "${path.module}/../Backend/CreateShortCodeLambda.py"
  output_path = "${path.module}/build/create_url.zip"
}

data "archive_file" "redirect" {
  type        = "zip"
  source_file  = "${path.module}/../Backend/RedirectLambda.py"
  output_path = "${path.module}/build/redirect.zip"
}

# ---------------------------------------------------------------------------
# Log groups (created explicitly so we control retention)
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "create_url" {
  name              = "/aws/lambda/${var.project_name}-create-url"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "redirect" {
  name              = "/aws/lambda/${var.project_name}-redirect"
  retention_in_days = var.log_retention_days
}

# ---------------------------------------------------------------------------
# Lambda functions
# ---------------------------------------------------------------------------
resource "aws_lambda_function" "create_url" {
  function_name = "${var.project_name}-create-url"
  role          = aws_iam_role.create_url.arn
  runtime       = "python3.12"
  handler       = "CreateShortCodeLambda.handler" 
  timeout       = 5
  memory_size   = 128

  filename         = data.archive_file.create_url.output_path
  source_code_hash = data.archive_file.create_url.output_base64sha256 # redeploy when code changes

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.urls.name
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.create_url,
    aws_iam_role_policy_attachment.create_url_logs,
  ]
}

resource "aws_lambda_function" "redirect" {
  function_name = "${var.project_name}-redirect"
  role          = aws_iam_role.redirect.arn
  runtime       = "python3.12"
  handler       = "RedirectLambda.handler"
  timeout       = 5
  memory_size   = 128

  filename         = data.archive_file.redirect.output_path
  source_code_hash = data.archive_file.redirect.output_base64sha256

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.urls.name
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.redirect,
    aws_iam_role_policy_attachment.redirect_logs,
  ]
}