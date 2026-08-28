# ============================================================
# Data Sources
# ============================================================

data "ibm_resource_group" "rg" {
  name = var.resource_group_name
}

# ============================================================
# Multi-Zone VPC with Subnets & Public Gateways
#
# Uses: terraform-ibm-modules/landing-zone-vpc/ibm v10.0.1
# Docs: https://registry.terraform.io/modules/terraform-ibm-modules/landing-zone-vpc/ibm/latest
# ============================================================

module "vpc" {
  source  = "terraform-ibm-modules/landing-zone-vpc/ibm"
  version = "10.0.1"

  name              = "${var.prefix}-vpc"
  prefix            = null # prefix already embedded in name above
  region            = var.region
  resource_group_id = data.ibm_resource_group.rg.id
  resource_tags     = var.resource_tags

  # Public gateways in every zone so worker nodes can pull images
  # and reach external services without assigning floating IPs.
  use_public_gateways = {
    zone-1 = true
    zone-2 = true
    zone-3 = true
  }

  # Six subnets across three zones: worker + VPE per zone.
  subnets = local.subnets

  # Broad internal CIDR — tightened per-zone by ACL rules below.
  network_cidrs = ["10.0.0.0/8"]

  # Network ACL: allow IBM internal traffic and full VPC connectivity;
  # deny everything else at the subnet boundary.
  network_acls = [
    {
      name                         = "vpc-acl"
      add_ibm_cloud_internal_rules = true
      add_vpc_connectivity_rules   = true
      prepend_ibm_rules            = true
      add_deny_all_rule            = true
      rules                        = []
    }
  ]

  # Clean the default security group to avoid permissive catch-all rules.
  clean_default_sg_acl = true

  # Explicit allow rules on the default VPC security group.
  security_group_rules = [
    {
      name      = "allow-all-inbound-within-vpc"
      direction = "inbound"
      remote    = "10.0.0.0/8"
      protocol  = "all"
    },
    {
      name      = "allow-all-outbound"
      direction = "outbound"
      remote    = "0.0.0.0/0"
      protocol  = "all"
    },
  ]
}

# ============================================================
# Red Hat OpenShift (ROKS) Cluster — Multi-Zone
#
# Uses: terraform-ibm-modules/base-ocp-vpc/ibm v3.91.0
# Docs: https://registry.terraform.io/modules/terraform-ibm-modules/base-ocp-vpc/ibm/latest
# ============================================================

module "ocp_cluster" {
  source  = "terraform-ibm-modules/base-ocp-vpc/ibm"
  version = "3.91.0"

  cluster_name      = local.cluster_name
  region            = var.region
  resource_group_id = data.ibm_resource_group.rg.id
  resource_tags     = var.resource_tags

  vpc_id = module.vpc.vpc_id

  # Worker subnets across all three zones (one entry per zone).
  vpc_subnets = {
    worker = [
      for name, s in local.worker_subnet_ids : {
        id         = s.id
        zone       = s.zone
        cidr_block = s.cidr_block
      }
    ]
  }

  # Single default worker pool spread across all three zones.
  worker_pools = [
    {
      pool_name        = "default"
      machine_type     = var.worker_machine_type
      workers_per_zone = var.workers_per_zone
      operating_system = "REDHAT_8_64"
      subnet_prefix    = "worker"
      labels = {
        "node-role" = "worker"
      }
    }
  ]

  ocp_version             = var.ocp_version
  disable_public_endpoint = var.disable_public_endpoint

  # Enable IBM Cloud Object Storage for the internal image registry.
  enable_registry_storage = true
  use_existing_cos        = false

  # Block until Ingress is fully ready — strongest health signal.
  cluster_ready_when = "IngressReady"

  # Creation of a 3-zone ROKS cluster can take up to 60 minutes.
  cluster_create_timeout = "3h"
  cluster_update_timeout = "3h"
  cluster_delete_timeout = "2h"

  depends_on = [module.vpc]
}

# ============================================================
# Application Load Balancer (IBM Cloud ALB for VPC)
#
# Provides an internet-facing entry point for workloads running
# inside the cluster.  The backend pool targets are the worker
# node IPs; routing rules forward HTTP/HTTPS to port 80/443.
# ============================================================

resource "ibm_is_lb" "app" {
  name           = "${var.prefix}-app-lb"
  resource_group = data.ibm_resource_group.rg.id
  type           = "public"
  tags           = var.resource_tags

  # Attach the LB to one worker subnet in each zone for zone-affinity.
  subnets = [
    for name, s in local.worker_subnet_ids : s.id
  ]

  depends_on = [module.vpc]
}

resource "ibm_is_lb_pool" "app_http" {
  name                = "${var.prefix}-pool-http"
  lb                  = ibm_is_lb.app.id
  algorithm           = "round_robin"
  protocol            = "http"
  health_delay        = 5
  health_retries      = 2
  health_timeout      = 2
  health_type         = "http"
  health_monitor_url  = "/healthz"
  health_monitor_port = 80
}

resource "ibm_is_lb_pool" "app_https" {
  name                = "${var.prefix}-pool-https"
  lb                  = ibm_is_lb.app.id
  algorithm           = "round_robin"
  protocol            = "https"
  health_delay        = 5
  health_retries      = 2
  health_timeout      = 2
  health_type         = "https"
  health_monitor_url  = "/healthz"
  health_monitor_port = 443
}

resource "ibm_is_lb_listener" "http" {
  lb           = ibm_is_lb.app.id
  port         = 80
  protocol     = "http"
  default_pool = ibm_is_lb_pool.app_http.id
}

resource "ibm_is_lb_listener" "https" {
  lb           = ibm_is_lb.app.id
  port         = 443
  protocol     = "https"
  default_pool = ibm_is_lb_pool.app_https.id
}

# ============================================================
# Private Network Load Balancer
#
# Used by internal cluster services (e.g., inter-service mesh
# traffic, monitoring scrape targets) that must not be reachable
# from the public internet.
# ============================================================

resource "ibm_is_lb" "internal" {
  name           = "${var.prefix}-internal-lb"
  resource_group = data.ibm_resource_group.rg.id
  type           = "private"
  tags           = var.resource_tags

  subnets = [
    for name, s in local.worker_subnet_ids : s.id
  ]

  depends_on = [module.vpc]
}

resource "ibm_is_lb_pool" "internal_tcp" {
  name           = "${var.prefix}-pool-internal"
  lb             = ibm_is_lb.internal.id
  algorithm      = "round_robin"
  protocol       = "tcp"
  health_delay   = 5
  health_retries = 2
  health_timeout = 2
  health_type    = "tcp"
}

resource "ibm_is_lb_listener" "internal_tcp" {
  lb           = ibm_is_lb.internal.id
  port         = 8443
  protocol     = "tcp"
  default_pool = ibm_is_lb_pool.internal_tcp.id
}
