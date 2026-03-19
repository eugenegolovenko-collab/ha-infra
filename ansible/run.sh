#!/bin/bash
# run.sh — generates inventory/hosts.yml from terraform output and runs the playbook
# Usage:
#   Step-by-step (recommended to avoid conflicts):
#      1. Network + web:
#         run.sh --tags etc_hosts,nginx
#      2. Monitoring:
#         run.sh --tags zabbix,zabbix_server
#      3. Logs:
#         run.sh --tags elastic,logs
#   Full stack:
#         run.sh

set -e

# Vault password file must exist before running
VAULT_PASS_FILE="$HOME/.ansible/.vault_pass"
if [ ! -f "$VAULT_PASS_FILE" ]; then
  echo "ERROR: Vault password file not found at $VAULT_PASS_FILE"
  echo "Create it with: mkdir -p ~/.ansible && echo 'YourVaultPassword' > $VAULT_PASS_FILE && chmod 600 $VAULT_PASS_FILE"
  exit 1
fi

TF_DIR="../terraform"

echo ">>> Getting outputs from Terraform..."
BASTION_DNS=$(terraform -chdir="$TF_DIR" output -raw bastion_dns)
IPS=$(terraform -chdir="$TF_DIR" output -json all_private_ips)

parse_ip() {
  echo "$IPS" | python3 -c "import sys,json; print(json.load(sys.stdin)['$1'])"
}

BASTION_IP=$(parse_ip bastion)
WEB1_IP=$(parse_ip web1)
WEB2_IP=$(parse_ip web2)
ELASTIC_IP=$(parse_ip elasticsearch)
ZABBIX_IP=$(parse_ip zabbix)
KIBANA_IP=$(parse_ip kibana)

echo ">>> Bastion: $BASTION_DNS"
echo ">>> web-1:   $WEB1_IP"
echo ">>> web-2:   $WEB2_IP"
echo ">>> elastic: $ELASTIC_IP"
echo ">>> zabbix:  $ZABBIX_IP"
echo ">>> kibana:  $KIBANA_IP"

PROXY="ssh -i ~/.ssh/keys/your-key.pem -o StrictHostKeyChecking=no -W %h:%p ec2-user@${BASTION_DNS}"

echo ">>> Generating inventory/hosts.yml..."
cat > inventory/hosts.yml << INVENTORY
all:
  vars:
    ansible_user: ec2-user
    ansible_ssh_private_key_file: ~/.ssh/keys/your-key.pem

  children:

    zabbix_server:
      hosts:
        zabbix.ha-infra.internal:
          ansible_host: ${ZABBIX_IP}
          ansible_ssh_common_args: >-
            -o StrictHostKeyChecking=no
            -o ProxyCommand="${PROXY}"

    kibana:
      hosts:
        kibana.ha-infra.internal:
          ansible_host: ${KIBANA_IP}
          ansible_ssh_common_args: >-
            -o StrictHostKeyChecking=no
            -o ProxyCommand="${PROXY}"

    web:
      hosts:
        web-1.ha-infra.internal:
          ansible_host: ${WEB1_IP}
          ansible_ssh_common_args: >-
            -o StrictHostKeyChecking=no
            -o ProxyCommand="${PROXY}"
        web-2.ha-infra.internal:
          ansible_host: ${WEB2_IP}
          ansible_ssh_common_args: >-
            -o StrictHostKeyChecking=no
            -o ProxyCommand="${PROXY}"

    elasticsearch:
      hosts:
        elasticsearch.ha-infra.internal:
          ansible_host: ${ELASTIC_IP}
          ansible_ssh_common_args: >-
            -o StrictHostKeyChecking=no
            -o ProxyCommand="${PROXY}"

    private:
      children:
        web:
        elasticsearch:

    bastion:
      hosts:
        bastion.ha-infra.internal:
          ansible_host: ${BASTION_DNS}
INVENTORY

# Exporting for localhost plays
ZABBIX_PUBLIC_IP=$(terraform -chdir="$TF_DIR" output -raw zabbix_public_ip)
export ZABBIX_PUBLIC_IP=${ZABBIX_PUBLIC_IP}
export WEB1_IP=${WEB1_IP}
export WEB2_IP=${WEB2_IP}
export ELASTIC_IP=${ELASTIC_IP}
export KIBANA_IP=${KIBANA_IP}
export BASTION_IP=${BASTION_IP}
export ZABBIX_IP=${ZABBIX_IP}

echo ">>> Launching ansible-playbook $@..."
ansible-playbook site.yml "$@" -v \
  -e "bastion_ip=${BASTION_IP}" \
  -e "web1_ip=${WEB1_IP}" \
  -e "web2_ip=${WEB2_IP}" \
  -e "elasticsearch_ip=${ELASTIC_IP}" \
  -e "zabbix_ip=${ZABBIX_IP}" \
  -e "kibana_ip=${KIBANA_IP}"
