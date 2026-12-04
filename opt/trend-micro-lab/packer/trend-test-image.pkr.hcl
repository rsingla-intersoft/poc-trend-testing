# 1. Create Packer template
cat <<'EOF' > /opt/trend-micro-lab/packer/trend-test-image.pkr.hcl
packer {
  required_plugins {
    openstack = {
      version = ">= 1.1.2"
      source  = "github.com/hashicorp/openstack"
    }
  }
}

variable "os_type" {
  type = string
}

variable "source_image_name" {
  type = string
}

variable "flavor" {
  type    = string
  default = "m1.medium"
}

variable "network_id" {
  type = string
}

variable "ssh_username" {
  type    = string
  default = "ec2-user"
}

source "openstack" "trend_test" {
  image_name              = "trend-test-${var.os_type}-${formatdate("YYYYMMDD-hhmm", timestamp())}"
  source_image_name       = var.source_image_name
  flavor                  = var.flavor
  networks                = [var.network_id]
  ssh_username            = var.ssh_username
  use_blockstorage_volume = false
}

build {
  sources = ["source.openstack.trend_test"]

  provisioner "shell" {
    inline = [
      "set -e",
      "if command -v apt-get >/dev/null 2>&1; then",
      "  sudo apt-get update -y && sudo apt-get install -y sysstat curl unzip bc python3 gnupg",
      "else",
      "  sudo dnf install -y sysstat curl unzip bc python3 || sudo yum install -y sysstat curl unzip bc python3",
      "fi",
      "sudo mkdir -p /opt/trend-micro-lab/scripts /opt/trend-micro-lab/run"
    ]
  }
}
EOF

# 2. Create Terraform files
cat <<'EOF' > /opt/trend-micro-lab/terraform/providers.tf
terraform {
  required_version = ">= 1.5"
  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 2.1"
    }
  }
}

provider "openstack" {}
EOF

cat <<'EOF' > /opt/trend-micro-lab/terraform/variables.tf
variable "os_type" {
  type = string
}

variable "instance_name" {
  type = string
}

variable "image_id" {
  type = string
}

variable "flavor_name" {
  type    = string
  default = "m1.medium"
}

variable "network_name" {
  type = string
}

variable "key_pair" {
  type = string
}

variable "security_groups" {
  type    = list(string)
  default = ["default"]
}
EOF

cat <<'EOF' > /opt/trend-micro-lab/terraform/main.tf
resource "openstack_compute_instance_v2" "test_vm" {
  name            = var.instance_name
  image_id        = var.image_id
  flavor_name     = var.flavor_name
  key_pair        = var.key_pair
  security_groups = var.security_groups

  network {
    name = var.network_name
  }

  metadata = {
    purpose = "trend-micro-regression"
    os_type = var.os_type
  }
}
EOF

cat <<'EOF' > /opt/trend-micro-lab/terraform/outputs.tf
output "vm_ip" {
  value = openstack_compute_instance_v2.test_vm.access_ip_v4
}

output "vm_name" {
  value = openstack_compute_instance_v2.test_vm.name
}
EOF

# 3. Grant jenkins ownership on /opt/trend-micro-lab so terraform state/workspaces and packer work cleanly
chown -R jenkins:jenkins /opt/trend-micro-lab
chmod -R u+rwX,go+rX /opt/trend-micro-lab
