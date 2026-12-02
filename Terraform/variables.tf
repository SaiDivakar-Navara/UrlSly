variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix for all resource names"
  type        = string
  default     = "url-shortener"
}

variable "allowed_origins" {
  description = "Frontend origins allowed to call the API (CORS). Must match how you open the frontend locally."
  type        = list(string)
  default     = ["http://localhost:5500", "http://127.0.0.1:5500"]
}

variable "log_retention_days" {
  description = "How long CloudWatch keeps Lambda logs"
  type        = number
  default     = 7
}