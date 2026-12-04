output "static_ip" {
  value = aws_eip.web.public_ip
}

output "bucket" {
  value = aws_s3_bucket.artifacts.bucket
}
