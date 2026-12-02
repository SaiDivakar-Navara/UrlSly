# "Who is allowed to assume this role?" -> the Lambda service
data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

# ---------------------------------------------------------------------------
# Lambda 1: create_url  (can ONLY write new items)
# ---------------------------------------------------------------------------
resource "aws_iam_role" "create_url" {
  name               = "${var.project_name}-create-url-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

# AWS-managed policy: lets the function write logs to CloudWatch
resource "aws_iam_role_policy_attachment" "create_url_logs" {
  role       = aws_iam_role.create_url.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "create_url_dynamodb" {
  name = "dynamodb-put"
  role = aws_iam_role.create_url.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["dynamodb:PutItem"]
      Resource = aws_dynamodb_table.urls.arn
    }]
  })
}

# ---------------------------------------------------------------------------
# Lambda 2: redirect  (can ONLY update existing items)
# ---------------------------------------------------------------------------
resource "aws_iam_role" "redirect" {
  name               = "${var.project_name}-redirect-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

resource "aws_iam_role_policy_attachment" "redirect_logs" {
  role       = aws_iam_role.redirect.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "redirect_dynamodb" {
  name = "dynamodb-update"
  role = aws_iam_role.redirect.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["dynamodb:UpdateItem"]
      Resource = aws_dynamodb_table.urls.arn
    }]
  })
}