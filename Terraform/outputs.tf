output "api_url" {
  description = "Base URL of the API (short links will use this domain)"
  value       = aws_apigatewayv2_stage.default.invoke_url
}

output "table_name" {
  description = "DynamoDB table that stores the links"
  value       = aws_dynamodb_table.urls.name
}

output "test_command" {
  description = "Create your first short link from the terminal"
  value       = "curl -X POST ${aws_apigatewayv2_stage.default.invoke_url}shorten -H 'Content-Type: application/json' -d '{\"url\": \"https://aws.amazon.com\"}'"
}