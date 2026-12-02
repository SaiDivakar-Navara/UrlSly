# The frontend runs on your laptop, so there is no S3 here.
# Terraform just writes frontend/config.js with the real API URL,
# so you never copy-paste it by hand after each apply.
resource "local_file" "frontend_config" {
  filename = "${path.module}/../frontend/config.js"
  content = templatefile("${path.module}/templates/config.js.tftpl", {
    api_url = trimsuffix(aws_apigatewayv2_stage.default.invoke_url, "/")
  })
}