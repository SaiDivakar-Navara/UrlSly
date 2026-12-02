output "api_url" {
  description = "Base URL of the API (short links will use this domain)"
  value       = aws_apigatewayv2_stage.default.invoke_url
}
