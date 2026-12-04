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
