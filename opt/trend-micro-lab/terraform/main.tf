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
