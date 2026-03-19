# High-Availability AWS Infrastructure with Terraform, Ansible, Zabbix, and ELK

A practical implementation of a fault-tolerant cloud infrastructure on AWS,
built with infrastructure-as-code principles. Designed to reflect real production
requirements: network segmentation, automated configuration, centralised monitoring,
and log management.

## Stack
- **Cloud:** AWS (VPC, EC2, ALB, NAT Gateway, DLM)
- **IaC:** Terraform
- **Configuration Management:** Ansible
- **Monitoring:** Zabbix 7.4
- **Logging:** Elasticsearch + Filebeat + Kibana (ELK)
- **Web:** Nginx (multi-AZ, behind ALB)

---

## Architecture

```
Internet
    │
    ▼
[ALB] ──────────────────── public subnets (10.0.1.0/24, 10.0.2.0/24)
    │                           │
    │                    [Bastion] [Zabbix] [Kibana]
    │
    ▼
[web-1 AZ1] [web-2 AZ2] ── private subnets (10.0.11.0/24, 10.0.12.0/24)
[Elasticsearch AZ1]
    │
    ▼
[NAT Gateway] ──► Internet
```

**Network layout:**
- Public subnets — ALB, Bastion, Zabbix, Kibana
- Private subnets — Web servers, Elasticsearch
- NAT Gateway — outbound internet access for private instances (placed in public subnet)
- Bastion — single entry point for SSH access to private hosts

---

## Infrastructure

| Host          | Subnet      | Type     | Role          |
|---------------|-------------|----------|---------------|
| bastion       | public AZ1  | t3.micro | SSH jump host |
| web-1         | private AZ1 | t3.micro | Nginx         |
| web-2         | private AZ2 | t3.micro | Nginx         |
| zabbix        | public AZ1  | t3.small | Zabbix Server |
| kibana        | public AZ1  | t3.small | Kibana        |
| elasticsearch | private AZ1 | t3.small | Elasticsearch |

Automated daily snapshots via AWS DLM — 7-day retention, all instances.

---

## What This Solves

A reliable, highly available infrastructure for a web service with the following requirements:
- Two Nginx web servers in separate Availability Zones — no single point of failure
- Web servers have no public IPs — all external access via ALB, outbound via NAT Gateway
- Full monitoring of all hosts using USE metrics (Zabbix)
- Centralised log management for web servers (ELK)
- Admin access only via SSH jump host, restricted to admin IP only
- Daily snapshots with 7-day retention for disaster recovery

---

## Key Engineering Decisions

| Decision                               | Reason                                                       |
|----------------------------------------|--------------------------------------------------------------|
| ALB in front of web servers            | Distributes traffic across AZs, enables health checks        |
| Bastion host as single SSH entry point | Security — all other ports closed                            |
| Zabbix for monitoring                  | Full-featured out-of-the-box solution, USE metrics dashboard |
| ELK for logging                        | Sufficient and proportional to project scope                 |
| DLM snapshots (daily, 7-day retention) | Lightweight disaster recovery without additional cost        |  

## Assumptions & Trade-offs

Built on AWS Free Tier — some production compromises were made intentionally:

| Trade-off                               | Production recommendation                                    |
|-----------------------------------------|--------------------------------------------------------------|
| Single NAT Gateway (AZ1 only)           | NAT Gateway in every AZ — placed in public subnet of each AZ |
| `/etc/hosts` instead of Route53         | Route53 Private Hosted Zone                                  |
| Minimum instance types (t3.micro/small) | Size according to actual load                                |

---

## How to Deploy

### Prerequisites
- AWS account (Free Tier is sufficient)
- Terraform installed
- Ansible installed
- SSH key pair for EC2 access

### 1. Infrastructure — Terraform

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars — set your admin IP and SSH key path
terraform init
terraform apply
```

### 2. Ansible Connectivity

Ansible runs from the admin host (external).
Private instances (web-1, web-2, Elasticsearch) are reached via ProxyCommand through Bastion:

```
Admin host → Bastion (public IP) → private instances
```

Configured in `inventory/hosts.yml`:
```yaml
web-1.ha-infra.internal:
  ansible_host: 10.0.11.x
  ansible_ssh_common_args: >-
    -o ProxyCommand="ssh -i ~/.ssh/keys/bastion-key.pem -W %h:%p ec2-user@<bastion_dns>"
```

> **Note:** An alternative approach would be to run Ansible directly from Bastion,
> which simplifies SSH configuration. Running from an external admin host was chosen
> to keep Bastion minimal and reduce its attack surface.

### 3. Secrets — Ansible Vault

Sensitive values (Zabbix DB password) are encrypted with `ansible-vault` and stored in git.
The vault password lives only on the admin machine - never in the repository.

**One-time setup:**
```bash
mkdir -p ~/.ansible
echo 'YourVaultPassword' > ~/.ansible/.vault_pass
chmod 600 ~/.ansible/.vault_pass
```

**Encrypt your password and paste into `roles/zabbix_server/defaults/main.yml`:**
```bash
ansible-vault encrypt_string 'YourDBPassword' --name 'zabbix_db_password'
```

`ansible.cfg` reads the vault password automatically via:
```ini
vault_password_file = ~/.ansible/.vault_pass
```

> `~/.ansible/.vault_pass` and `inventory/hosts.yml` are excluded from git via `.gitignore`

### 4. Configuration — Ansible

`run.sh` automatically pulls instance IPs from Terraform output and generates `inventory/hosts.yml`.

```bash
# Full stack deployment
bash run.sh

# Step-by-step (recommended to avoid conflicts)
bash run.sh --tags etc_hosts,nginx       # Network + web servers
bash run.sh --tags zabbix,zabbix_server  # Monitoring
bash run.sh --tags elastic,logs          # Logging
```

### 5. Access

| Service   | Access                    |
|-----------|---------------------------|
| Web site  | `http://<alb_dns>`        |
| Zabbix UI | `http://<zabbix_ip>`      |
| Kibana    | `http://<kibana_ip>:5601` |
| SSH       | Via bastion only          |

> All UI access restricted to admin IP defined in `terraform.tfvars`

---