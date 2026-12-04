output "vm_ip" {
  value = openstack_compute_instance_v2.test_vm.access_ip_v4
}

output "vm_name" {
  value = openstack_compute_instance_v2.test_vm.name
}
