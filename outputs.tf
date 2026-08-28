# ============================================================
# VPC Outputs
# ============================================================

output "vpc_id" {
  description = "The ID of the provisioned VPC."
  value       = module.vpc.vpc_id
}

output "vpc_crn" {
  description = "The CRN of the provisioned VPC."
  value       = module.vpc.vpc_crn
}

output "vpc_name" {
  description = "The name of the provisioned VPC."
  value       = module.vpc.vpc_name
}

output "subnet_ids" {
  description = "Flat list of all subnet IDs provisioned inside the VPC."
  value       = module.vpc.subnet_ids
}

output "subnet_detail_list" {
  description = "List of subnet objects (name, ID, CIDR, zone) provisioned inside the VPC."
  value       = module.vpc.subnet_detail_list
}

output "public_gateways" {
  description = "Map of public gateway IDs keyed by zone."
  value       = module.vpc.public_gateways
}

# ============================================================
# OpenShift Cluster Outputs
# ============================================================

output "cluster_id" {
  description = "The IBM Cloud cluster ID of the ROKS cluster."
  value       = module.ocp_cluster.cluster_id
}

output "cluster_name" {
  description = "The name of the ROKS cluster."
  value       = module.ocp_cluster.cluster_name
}

output "cluster_crn" {
  description = "The CRN of the ROKS cluster."
  value       = module.ocp_cluster.cluster_crn
}

output "ocp_version" {
  description = "The OpenShift version running on the cluster."
  value       = module.ocp_cluster.ocp_version
}

output "ingress_hostname" {
  description = "The wildcard Ingress subdomain hostname assigned to the cluster."
  value       = module.ocp_cluster.ingress_hostname
}

output "public_service_endpoint_url" {
  description = "Public API server endpoint URL (empty if the public endpoint is disabled)."
  value       = module.ocp_cluster.public_service_endpoint_url
}

output "private_service_endpoint_url" {
  description = "Private API server endpoint URL."
  value       = module.ocp_cluster.private_service_endpoint_url
}

output "master_url" {
  description = "Kubernetes master URL."
  value       = module.ocp_cluster.master_url
}

# ============================================================
# Load Balancer Outputs
# ============================================================

output "app_lb_hostname" {
  description = "Public hostname of the internet-facing application load balancer."
  value       = ibm_is_lb.app.hostname
}

output "app_lb_id" {
  description = "Resource ID of the internet-facing application load balancer."
  value       = ibm_is_lb.app.id
}

output "internal_lb_hostname" {
  description = "Private hostname of the internal network load balancer."
  value       = ibm_is_lb.internal.hostname
}

output "internal_lb_id" {
  description = "Resource ID of the internal network load balancer."
  value       = ibm_is_lb.internal.id
}
