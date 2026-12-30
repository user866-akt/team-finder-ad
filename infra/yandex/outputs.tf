output "cluster_id" {
  value = yandex_kubernetes_cluster.main.id
}

output "folder_id" {
  value = var.folder_id
}

output "kube_context" {
  value = "${var.name}-yandex"
}

output "gwin_namespace" {
  value = var.gwin_namespace
}

output "gwin_service_account_id" {
  value = yandex_iam_service_account.gwin.id
}

output "gwin_service_account_name" {
  value = local.gwin_service_account_name
}

output "alb_subnet_id" {
  value = yandex_vpc_subnet.alb.id
}

output "alb_security_group_id" {
  value = yandex_vpc_security_group.alb.id
}

output "alb_ip" {
  value = yandex_vpc_address.alb.external_ipv4_address[0].address
}

output "alb_group_name" {
  value = var.name
}

output "frontend_host" {
  value = local.hosts.frontend
}

output "backend_host" {
  value = local.hosts.backend
}
