# scripts/bootstrap.sh
#!/usr/bin/env bash
# Prepares a fresh sandbox: installs Ansible if needed, then runs the playbook.
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v ansible-playbook >/dev/null 2>&1; then
  sudo apt-get update -y
  sudo apt-get install -y ansible
fi
ansible-playbook -i ansible/inventory.ini ansible/site.yml

# The docker group was just added; sg applies it to this one command
sg docker -c "./scripts/up.sh"
