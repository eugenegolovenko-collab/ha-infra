# compute.tf
# compute layer: (Bastion, Web, ALB, Elasticsearch, Kibana, Zabbix)

resource "aws_eip" "bastion_eip" {
  domain = "vpc"

  tags = {
    Project = "ha-infra"
    Role    = "bastion"
    Name    = "bastion-eip"
  }
}

# Bastion Host
resource "aws_instance" "bastion" {
  ami                         = var.ami_id
  instance_type               = var.bastion_instance_type
  subnet_id                   = aws_subnet.public_az1.id
  vpc_security_group_ids      = [aws_security_group.bastion_sg.id]
  associate_public_ip_address = false
  key_name                    = var.ssh_key_name
  iam_instance_profile        = aws_iam_instance_profile.bastion_profile.name

  user_data = <<-EOF
    #!/bin/bash
    hostnamectl set-hostname bastion.${var.private_zone_name}
  EOF

  tags = {
    Project  = "ha-infra"
    Role     = "bastion"
    Name     = "bastion"
    Hostname = "bastion"
  }
}

# Association Bastion with Elastic IP
resource "aws_eip_association" "bastion_assoc" {
  instance_id   = aws_instance.bastion.id
  allocation_id = aws_eip.bastion_eip.id
}

# Web Servers (x2, private, AZ1 + AZ2)
resource "aws_instance" "web" {
  count                       = 2
  ami                         = var.ami_id
  instance_type               = var.web_instance_type
  subnet_id                   = element([aws_subnet.private_az1.id, aws_subnet.private_az2.id], count.index)
  vpc_security_group_ids      = [aws_security_group.web_sg.id]
  associate_public_ip_address = false
  key_name                    = var.ssh_key_name

  user_data = <<-EOF
    #!/bin/bash
    hostnamectl set-hostname web-${count.index + 1}.${var.private_zone_name}
  EOF

  tags = {
    Project  = "ha-infra"
    Role     = "web"
    Name     = "web-${count.index + 1}"
    Hostname = "web-${count.index + 1}"
  }
}

# ALB
resource "aws_lb" "app_alb" {
  name               = "app-alb"
  internal           = false
  load_balancer_type = "application"
  subnets            = [aws_subnet.public_az1.id, aws_subnet.public_az2.id]
  security_groups    = [aws_security_group.alb_sg.id]

  tags = {
    Name    = "app-alb"
    Project = "ha-infra"
  }
}

# Target Group for web-servers
resource "aws_lb_target_group" "web_tg" {
  name        = "web-tg"
  port        = 80
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "instance"

  health_check {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200-399"
  }
}

# Registration of web instances in Target Group
resource "aws_lb_target_group_attachment" "web_tg_attach" {
  count            = 2
  target_group_arn = aws_lb_target_group.web_tg.arn
  target_id        = aws_instance.web[count.index].id
  port             = 80
}

# ALB Listener
resource "aws_lb_listener" "alb_listener" {
  load_balancer_arn = aws_lb.app_alb.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web_tg.arn
  }
}

# Zabbix Server (public, AZ1) - t3.small, needs at least 2GB of RAM
resource "aws_instance" "zabbix" {
  ami                         = var.ami_id
  instance_type               = var.zabbix_instance_type
  subnet_id                   = aws_subnet.public_az1.id
  vpc_security_group_ids      = [aws_security_group.zabbix_sg.id]
  associate_public_ip_address = true
  key_name                    = var.ssh_key_name

  user_data = <<-EOF
    #!/bin/bash
    hostnamectl set-hostname zabbix.${var.private_zone_name}
  EOF

  tags = {
    Project  = "ha-infra"
    Role     = "zabbix"
    Name     = "zabbix"
    Hostname = "zabbix"
  }
}

# Elasticsearch (private, AZ1) - t3.small, needs at least 2GB of RAM
resource "aws_instance" "elasticsearch" {
  ami                         = var.ami_id
  instance_type               = var.elastic_instance_type
  subnet_id                   = aws_subnet.private_az1.id
  vpc_security_group_ids      = [aws_security_group.elastic_sg.id]
  associate_public_ip_address = false
  key_name                    = var.ssh_key_name

  user_data = <<-EOF
    #!/bin/bash
    hostnamectl set-hostname elasticsearch.${var.private_zone_name}
  EOF

  tags = {
    Project  = "ha-infra"
    Role     = "elasticsearch"
    Name     = "elasticsearch"
    Hostname = "elasticsearch"
  }
}

# Kibana (public, AZ1)
resource "aws_instance" "kibana" {
  ami                         = var.ami_id
  instance_type               = var.kibana_instance_type
  subnet_id                   = aws_subnet.public_az1.id
  vpc_security_group_ids      = [aws_security_group.kibana_sg.id]
  associate_public_ip_address = true
  key_name                    = var.ssh_key_name

  user_data = <<-EOF
    #!/bin/bash
    hostnamectl set-hostname kibana.${var.private_zone_name}
  EOF

  tags = {
    Project  = "ha-infra"
    Role     = "kibana"
    Name     = "kibana"
    Hostname = "kibana"
  }
}
