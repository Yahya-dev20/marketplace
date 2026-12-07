terraform {
  required_version = ">= 1.6.0"
  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "0.11.0"
    }
  }
}

provider "kind" {}

# On a new workstation this creates the local cluster used by Jenkins and
# Ansible. Existing manually created clusters must not be applied over.
resource "kind_cluster" "marketplace" {
  name           = "devops-marketplace"
  node_image     = "kindest/node:v1.37.0"
  wait_for_ready = true
}

output "kubectl_context" {
  value = "kind-${kind_cluster.marketplace.name}"
}
