output "static_ip" {
  value = aws_eip.web.public_ip
}

output "bucket" {
  value = aws_s3_bucket.artifacts.bucket
}

output "github_variables" {
  description = "Add these as GitHub repository variables."
  value = {
    AWS_REGION      = var.region
    ARTIFACT_BUCKET = aws_s3_bucket.artifacts.bucket
    INSTANCE_ID     = aws_instance.web.id
    APP_URL         = "http://${aws_eip.web.public_ip}"
  }
}
