output "static_ip" {
  value = aws_eip.web.public_ip
}
