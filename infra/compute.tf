data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

resource "aws_key_pair" "admin" {
  key_name   = "${var.project}-admin"
  public_key = var.ssh_public_key
}

resource "aws_instance" "web" {
  ami                         = data.aws_ssm_parameter.ubuntu.value
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.web.id]
  key_name                    = aws_key_pair.admin.key_name
  iam_instance_profile        = aws_iam_instance_profile.instance.name
  associate_public_ip_address = true # internet during first boot, before the static IP attaches

  user_data = templatefile("${path.module}/templates/cloud-init.yaml.tftpl", {
    landing_page = base64encode(file("${path.module}/templates/index.html"))
    nginx_site   = base64encode(file("${path.module}/templates/nginx.conf"))
  })
  user_data_replace_on_change = true # rebuilds the VM; the database on it is lost

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 1          # containers cannot reach the VM's credentials
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 20
    encrypted   = true
  }

  tags = { Name = "${var.project}-web" }

  lifecycle {
    ignore_changes  = [ami] # a newer Ubuntu image must not silently replace the VM
    prevent_destroy = true
  }

  depends_on = [aws_route_table_association.public]
}

resource "aws_eip" "web" {
  domain     = "vpc"
  instance   = aws_instance.web.id
  depends_on = [aws_internet_gateway.main]
  tags       = { Name = var.project }
}
