# outputs.tf

output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnets" {
  value = [
    aws_subnet.public_az1.id,
    aws_subnet.public_az2.id
  ]
}

output "private_subnets" {
  value = [
    aws_subnet.private_az1.id,
    aws_subnet.private_az2.id
  ]
}

output "bastion_public_ip" {
  value = aws_eip.bastion_eip.public_ip
}

# use public_dns from EIP, not from instance
# (instance's associate_public_ip_address = false, so public_dns is empty)
output "bastion_dns" {
  value = aws_eip.bastion_eip.public_dns
}

output "web_private_ips" {
  value = aws_instance.web[*].private_ip
}

output "web_private_dns" {
  value = [for w in aws_instance.web : w.private_dns]
}

output "alb_dns_name" {
  value       = aws_lb.app_alb.dns_name
  description = "ALB DNS — use for curl -v <alb_dns_name>:80"
}

output "elastic_private_ip" {
  value = aws_instance.elasticsearch.private_ip
}

output "elastic_dns" {
  value = aws_instance.elasticsearch.private_dns
}

output "zabbix_public_ip" {
  value = aws_instance.zabbix.public_ip
}

output "zabbix_dns" {
  value = aws_instance.zabbix.public_dns
}

output "kibana_public_ip" {
  value = aws_instance.kibana.public_ip
}

output "kibana_dns" {
  value = aws_instance.kibana.public_dns
}

# For Ansible etc_hosts roles
output "all_private_ips" {
  description = "All private IPs for /etc/hosts"
  value = {
    bastion       = aws_instance.bastion.private_ip
    web1          = aws_instance.web[0].private_ip
    web2          = aws_instance.web[1].private_ip
    elasticsearch = aws_instance.elasticsearch.private_ip
    zabbix        = aws_instance.zabbix.private_ip
    kibana        = aws_instance.kibana.private_ip
  }
}
