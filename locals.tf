locals {
  # Derive zone names from the region — IBM Cloud follows the "<region>-<n>" pattern.
  zones = [
    "${var.region}-1",
    "${var.region}-2",
    "${var.region}-3",
  ]

  # ------------------------------------------------------------------ #
  # Subnet layout
  #
  # Each zone receives two /24 subnets drawn from the 10.0.0.0/8 space:
  #   • worker   – OpenShift worker nodes              (10.<zone>.0.0/24)
  #   • vpe      – Virtual Private Endpoints           (10.<zone>.1.0/24)
  #
  # Zone numbering: z1 → 10.10.x, z2 → 10.20.x, z3 → 10.30.x
  # ------------------------------------------------------------------ #
  subnet_cidr_map = {
    "zone-1" = { worker = "10.10.0.0/24", vpe = "10.10.1.0/24" }
    "zone-2" = { worker = "10.20.0.0/24", vpe = "10.20.1.0/24" }
    "zone-3" = { worker = "10.30.0.0/24", vpe = "10.30.1.0/24" }
  }

  # Subnet definitions consumed by the landing-zone-vpc module.
  subnets = {
    zone-1 = [
      {
        name           = "worker-zone-1"
        cidr           = local.subnet_cidr_map["zone-1"].worker
        acl_name       = "vpc-acl"
        public_gateway = true
        no_addr_prefix = false
      },
      {
        name           = "vpe-zone-1"
        cidr           = local.subnet_cidr_map["zone-1"].vpe
        acl_name       = "vpc-acl"
        public_gateway = false
        no_addr_prefix = false
      },
    ]
    zone-2 = [
      {
        name           = "worker-zone-2"
        cidr           = local.subnet_cidr_map["zone-2"].worker
        acl_name       = "vpc-acl"
        public_gateway = true
        no_addr_prefix = false
      },
      {
        name           = "vpe-zone-2"
        cidr           = local.subnet_cidr_map["zone-2"].vpe
        acl_name       = "vpc-acl"
        public_gateway = false
        no_addr_prefix = false
      },
    ]
    zone-3 = [
      {
        name           = "worker-zone-3"
        cidr           = local.subnet_cidr_map["zone-3"].worker
        acl_name       = "vpc-acl"
        public_gateway = true
        no_addr_prefix = false
      },
      {
        name           = "vpe-zone-3"
        cidr           = local.subnet_cidr_map["zone-3"].vpe
        acl_name       = "vpc-acl"
        public_gateway = false
        no_addr_prefix = false
      },
    ]
    zone-4 = null
  }

  # ------------------------------------------------------------------ #
  # Worker subnet IDs — passed to the OCP module.
  # The landing-zone-vpc module returns a flat list; we filter by name.
  # ------------------------------------------------------------------ #
  worker_subnet_ids = {
    for s in module.vpc.subnet_detail_list :
    s.name => { id = s.id, zone = s.zone, cidr_block = s.cidr }
    if can(regex("^worker-zone-", s.name))
  }

  # Cluster name derived from prefix for consistency.
  cluster_name = "${var.prefix}-roks"
}
