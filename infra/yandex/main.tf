locals {
  gwin_service_account_name = "gwin"
  pods_cidr                 = "10.112.0.0/16"
  services_cidr             = "10.96.0.0/16"
  hosts = {
    frontend = "app.${trimsuffix(var.domain, ".")}"
    backend  = "api.${trimsuffix(var.domain, ".")}"
  }
}

resource "yandex_vpc_network" "main" {
  name = var.name
}

resource "yandex_vpc_subnet" "nodes" {
  name           = "${var.name}-nodes"
  network_id     = yandex_vpc_network.main.id
  zone           = var.zone
  v4_cidr_blocks = ["10.10.0.0/24"]
}

resource "yandex_vpc_subnet" "alb" {
  name           = "${var.name}-alb"
  network_id     = yandex_vpc_network.main.id
  zone           = var.zone
  v4_cidr_blocks = ["10.10.1.0/24"]
}

resource "yandex_vpc_address" "alb" {
  name = "${var.name}-alb"

  external_ipv4_address {
    zone_id = var.zone
  }
}

resource "yandex_vpc_security_group" "alb" {
  name       = "${var.name}-alb"
  network_id = yandex_vpc_network.main.id

  ingress {
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    protocol          = "TCP"
    port              = 30080
    predefined_target = "loadbalancer_healthchecks"
  }

  egress {
    protocol       = "TCP"
    from_port      = 30000
    to_port        = 32767
    v4_cidr_blocks = yandex_vpc_subnet.nodes.v4_cidr_blocks
  }
}

resource "yandex_vpc_security_group" "cluster" {
  name       = "${var.name}-cluster"
  network_id = yandex_vpc_network.main.id

  ingress {
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = [var.operator_cidr]
  }

  ingress {
    protocol       = "TCP"
    port           = 6443
    v4_cidr_blocks = [var.operator_cidr]
  }

  ingress {
    protocol          = "ANY"
    predefined_target = "self_security_group"
  }

  ingress {
    protocol       = "ANY"
    v4_cidr_blocks = [local.pods_cidr, local.services_cidr]
  }

  ingress {
    protocol       = "ICMP"
    v4_cidr_blocks = ["10.0.0.0/8"]
  }

  ingress {
    protocol          = "TCP"
    predefined_target = "loadbalancer_healthchecks"
    from_port         = 0
    to_port           = 65535
  }

  ingress {
    protocol          = "TCP"
    from_port         = 30000
    to_port           = 32767
    security_group_id = yandex_vpc_security_group.alb.id
  }

  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_iam_service_account" "cluster" {
  name = "${var.name}-cluster"
}

resource "yandex_resourcemanager_folder_iam_member" "cluster" {
  for_each = toset([
    "k8s.clusters.agent",
    "vpc.publicAdmin",
    "load-balancer.admin",
    "container-registry.images.puller",
  ])

  folder_id = var.folder_id
  role      = each.value
  member    = "serviceAccount:${yandex_iam_service_account.cluster.id}"
}

resource "yandex_kubernetes_cluster" "main" {
  name                    = var.name
  network_id              = yandex_vpc_network.main.id
  service_account_id      = yandex_iam_service_account.cluster.id
  node_service_account_id = yandex_iam_service_account.cluster.id
  release_channel         = "REGULAR"
  network_policy_provider = "CALICO"
  cluster_ipv4_ranges     = [local.pods_cidr]
  service_ipv4_range      = local.services_cidr

  master {
    version            = var.kubernetes_version
    public_ip          = true
    security_group_ids = [yandex_vpc_security_group.cluster.id]

    zonal {
      zone      = var.zone
      subnet_id = yandex_vpc_subnet.nodes.id
    }
  }

  workload_identity_federation {
    enabled = true
  }

  depends_on = [yandex_resourcemanager_folder_iam_member.cluster]
}

resource "yandex_kubernetes_node_group" "main" {
  cluster_id = yandex_kubernetes_cluster.main.id
  name       = "${var.name}-workers"
  version    = var.kubernetes_version

  allocation_policy {
    location {
      zone = var.zone
    }
  }

  instance_template {
    platform_id = "standard-v3"

    resources {
      cores  = var.node_cores
      memory = var.node_memory
    }

    boot_disk {
      type = "network-hdd"
      size = 40
    }

    network_interface {
      nat                = true
      subnet_ids         = [yandex_vpc_subnet.nodes.id]
      security_group_ids = [yandex_vpc_security_group.cluster.id]
    }

    container_runtime {
      type = "containerd"
    }
  }

  scale_policy {
    fixed_scale {
      size = 1
    }
  }

  workload_identity_federation {
    enabled = true
  }
}

resource "yandex_iam_service_account" "gwin" {
  name = "${var.name}-gwin"
}

resource "yandex_resourcemanager_folder_iam_member" "gwin" {
  for_each = toset([
    "alb.editor",
    "certificate-manager.certificates.downloader",
    "certificate-manager.editor",
    "compute.viewer",
    "k8s.viewer",
    "vpc.publicAdmin",
  ])

  folder_id = var.folder_id
  role      = each.value
  member    = "serviceAccount:${yandex_iam_service_account.gwin.id}"
}

data "yandex_kubernetes_cluster" "main" {
  cluster_id = yandex_kubernetes_cluster.main.id
}

resource "yandex_iam_workload_identity_oidc_federation" "gwin" {
  name      = "${var.name}-gwin"
  folder_id = var.folder_id
  issuer    = data.yandex_kubernetes_cluster.main.workload_identity_federation[0].issuer
  audiences = [data.yandex_kubernetes_cluster.main.workload_identity_federation[0].issuer]
  jwks_url  = data.yandex_kubernetes_cluster.main.workload_identity_federation[0].jwks_uri
}

resource "yandex_iam_workload_identity_federated_credential" "gwin" {
  federation_id       = yandex_iam_workload_identity_oidc_federation.gwin.id
  service_account_id  = yandex_iam_service_account.gwin.id
  external_subject_id = "system:serviceaccount:${var.gwin_namespace}:${local.gwin_service_account_name}"
}

resource "yandex_dns_recordset" "app" {
  for_each = var.dns_zone_id == null ? {} : local.hosts

  zone_id = var.dns_zone_id
  name    = "${each.value}."
  type    = "A"
  ttl     = 300
  data    = [yandex_vpc_address.alb.external_ipv4_address[0].address]
}
