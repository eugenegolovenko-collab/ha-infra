# security_groups.tf

# Bastion Host SG
resource "aws_security_group" "bastion_sg" {
  name        = "bastion-sg"
  vpc_id      = aws_vpc.main.id
  description = "Bastion host SSH access"

  # Ingress: SSH only from allowed admin IP
  dynamic "ingress" {
    for_each = var.admin_allowed_ips
    content {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  # Egress: all outgoing traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "bastion-sg"
  }
}

resource "aws_security_group_rule" "bastion_zabbix_agent" {
  type                     = "ingress"
  from_port                = 10050
  to_port                  = 10050
  protocol                 = "tcp"
  security_group_id        = aws_security_group.bastion_sg.id
  source_security_group_id = aws_security_group.zabbix_sg.id
  description              = "Zabbix agent on bastion"
}

# ALB SG
resource "aws_security_group" "alb_sg" {
  name        = "alb-sg"
  vpc_id      = aws_vpc.main.id
  description = "ALB access"

  # Ingress: HTTP from internet
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "alb-sg"
  }
}

# Web SG
resource "aws_security_group" "web_sg" {
  name        = "web-sg"
  vpc_id      = aws_vpc.main.id
  description = "Web servers"

  # Ingress: SSH from Bastion
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  # Ingress for Zabbix Agent
  ingress {
    from_port       = 10050
    to_port         = 10050
    protocol        = "tcp"
    security_groups = [aws_security_group.zabbix_sg.id]
  }

  # Egress: all outgoing traffic (through NAT)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "web-sg"
  }
}

# Rules for breaking the alb_sg <-> web_sg loop
# created separately, after both _sg

# ALB → Web: egress port 80
resource "aws_security_group_rule" "alb_egress_to_web" {
  type                     = "egress"
  from_port                = 80
  to_port                  = 80
  protocol                 = "tcp"
  security_group_id        = aws_security_group.alb_sg.id
  source_security_group_id = aws_security_group.web_sg.id
  description              = "ALB egress to web servers"
}

# Web ← ALB: ingress port 80
resource "aws_security_group_rule" "web_ingress_from_alb" {
  type                     = "ingress"
  from_port                = 80
  to_port                  = 80
  protocol                 = "tcp"
  security_group_id        = aws_security_group.web_sg.id
  source_security_group_id = aws_security_group.alb_sg.id
  description              = "Web ingress from ALB"
}

# Elasticsearch SG
resource "aws_security_group" "elastic_sg" {
  name        = "elastic-sg"
  vpc_id      = aws_vpc.main.id
  description = "Elasticsearch"

  # Ingress: REST API from Kibana
  ingress {
    from_port       = 9200
    to_port         = 9200
    protocol        = "tcp"
    security_groups = [aws_security_group.kibana_sg.id]
  }

  # Ingress: REST API from Filebeat (web-servers)
  ingress {
    from_port       = 9200
    to_port         = 9200
    protocol        = "tcp"
    security_groups = [aws_security_group.web_sg.id]
  }

  # Ingress: SSH from Bastion
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  # Ingress for Zabbix Agent
  ingress {
    from_port       = 10050
    to_port         = 10050
    protocol        = "tcp"
    security_groups = [aws_security_group.zabbix_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "elastic-sg"
  }
}

# Zabbix SG
resource "aws_security_group" "zabbix_sg" {
  name        = "zabbix-sg"
  vpc_id      = aws_vpc.main.id
  description = "Zabbix server"

  # Ingress: Zabbix Web UI (HTTP) only from admin IP
  dynamic "ingress" {
    for_each = var.admin_allowed_ips
    content {
      from_port   = 80
      to_port     = 80
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  # Ingress: Zabbix traps from agents (active, agent > server, :10051)
  ingress {
    from_port   = 10051
    to_port     = 10051
    protocol    = "tcp"
    cidr_blocks = [aws_subnet.private_az1.cidr_block, aws_subnet.private_az2.cidr_block]
  }

  # Ingress: SSH from Bastion
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  # Egress: all outgoing (needed for polling agents on 10050)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "zabbix-sg"
  }
}

# Kibana SG
resource "aws_security_group" "kibana_sg" {
  name        = "kibana-sg"
  vpc_id      = aws_vpc.main.id
  description = "Kibana dashboard"

  # Ingress: Kibana UI only from admin IP
  dynamic "ingress" {
    for_each = var.admin_allowed_ips
    content {
      from_port   = 5601
      to_port     = 5601
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  # Ingress: SSH from Bastion
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  # Ingress for Zabbix Agent
  ingress {
    from_port       = 10050
    to_port         = 10050
    protocol        = "tcp"
    security_groups = [aws_security_group.zabbix_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "kibana-sg"
  }
}
