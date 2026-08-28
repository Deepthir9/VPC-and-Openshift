# VPC + OpenShift Container Platform — Terraform

Provisions a production-ready container platform on IBM Cloud comprising:

- **Multi-zone VPC** (3 availability zones) with public gateways
- **Six subnets** across the three zones — worker and VPE tiers per zone
- **Network ACLs** and a hardened default security group
- **Red Hat OpenShift (ROKS) cluster** spread across all three zones
- **Internet-facing Application Load Balancer** (HTTP/HTTPS listeners)
- **Private Network Load Balancer** for internal cluster services

## Architecture

```
IBM Cloud Region (e.g. us-south)
│
└── VPC: <prefix>-vpc
    ├── Zone 1 (us-south-1)
    │   ├── Subnet: worker-zone-1  10.10.0.0/24  ← OCP worker nodes
    │   ├── Subnet: vpe-zone-1     10.10.1.0/24  ← Virtual Private Endpoints
    │   └── Public Gateway
    ├── Zone 2 (us-south-2)
    │   ├── Subnet: worker-zone-2  10.20.0.0/24
    │   ├── Subnet: vpe-zone-2     10.20.1.0/24
    │   └── Public Gateway
    └── Zone 3 (us-south-3)
        ├── Subnet: worker-zone-3  10.30.0.0/24
        ├── Subnet: vpe-zone-3     10.30.1.0/24
        └── Public Gateway

OpenShift Cluster: <prefix>-roks
├── Default worker pool  (bx2.4x16 × 2 per zone = 6 nodes total)
├── Public ALB:   <prefix>-app-lb      ← ports 80 / 443
└── Private NLB:  <prefix>-internal-lb ← port 8443
```

## Modules Used

| Module | Version | Purpose |
|--------|---------|---------|
| [`terraform-ibm-modules/landing-zone-vpc/ibm`](https://registry.terraform.io/modules/terraform-ibm-modules/landing-zone-vpc/ibm/latest) | 10.0.1 | VPC, subnets, public gateways, ACLs, security groups |
| [`terraform-ibm-modules/base-ocp-vpc/ibm`](https://registry.terraform.io/modules/terraform-ibm-modules/base-ocp-vpc/ibm/latest) | 3.91.0 | Red Hat OpenShift (ROKS) cluster |

## Prerequisites

| Requirement | Version |
|-------------|---------|
| Terraform CLI | >= 1.9.0 |
| IBM Cloud provider | >= 2.5.0 |
| IBM Cloud account | Pay-As-You-Go or Subscription |

The IBM Cloud account must have the following IAM permissions:

- **VPC Infrastructure**: Editor or higher on the target resource group
- **Kubernetes Service**: Administrator on the target resource group
- **Cloud Object Storage**: Editor (for the internal image registry bucket)

## Quick Start

### 1. Clone and enter the directory

```bash
git clone <repo-url>
cd VPC-and-Openshift
```

### 2. Supply your API key via environment variable

```bash
export TF_VAR_ibmcloud_api_key="<your-ibmcloud-api-key>"
```

> **Never** paste the API key into a `.tfvars` file or hardcode it in source.

### 3. Create your variable file

```bash
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars — set resource_group_name and any other overrides
```

### 4. Initialise, plan, and apply

```bash
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

Cluster creation takes approximately **30–45 minutes** on the first `apply`.

### 5. Retrieve cluster credentials

```bash
# Install the IBM Cloud CLI plug-in if needed
ibmcloud plugin install container-service

ibmcloud login --apikey "$TF_VAR_ibmcloud_api_key" -r us-south
ibmcloud oc cluster config --cluster "$(terraform output -raw cluster_name)"

kubectl get nodes
oc get co   # check ClusterOperators
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| `ibmcloud_api_key` | IBM Cloud API key (use env var `TF_VAR_ibmcloud_api_key`) | `string` | — | ✅ |
| `resource_group_name` | Existing resource group name | `string` | — | ✅ |
| `prefix` | Resource name prefix | `string` | `ocp-platform` | |
| `region` | IBM Cloud region | `string` | `us-south` | |
| `ocp_version` | OpenShift version (e.g. `4.17`) | `string` | `null` | |
| `worker_machine_type` | Worker node flavour | `string` | `bx2.4x16` | |
| `workers_per_zone` | Worker nodes per zone | `number` | `2` | |
| `disable_public_endpoint` | Disable the public API endpoint | `bool` | `false` | |
| `resource_tags` | User-defined tags for all resources | `list(string)` | `[]` | |

## Outputs

| Name | Description |
|------|-------------|
| `vpc_id` | VPC resource ID |
| `vpc_crn` | VPC CRN |
| `vpc_name` | VPC name |
| `subnet_ids` | All subnet IDs |
| `subnet_detail_list` | Subnet objects (name, ID, CIDR, zone) |
| `public_gateways` | Public gateway map keyed by zone |
| `cluster_id` | OpenShift cluster ID |
| `cluster_name` | OpenShift cluster name |
| `cluster_crn` | OpenShift cluster CRN |
| `ocp_version` | Installed OpenShift version |
| `ingress_hostname` | Wildcard Ingress subdomain |
| `public_service_endpoint_url` | Public API server URL |
| `private_service_endpoint_url` | Private API server URL |
| `master_url` | Kubernetes master URL |
| `app_lb_hostname` | Public ALB hostname |
| `app_lb_id` | Public ALB resource ID |
| `internal_lb_hostname` | Private NLB hostname |
| `internal_lb_id` | Private NLB resource ID |

## Extending the Configuration

### Add a KMS encryption key

Pass a `kms_config` block in the `ocp_cluster` module call in [`main.tf`](main.tf):

```hcl
kms_config = {
  crk_id           = "<root-key-id>"
  instance_id      = "<kms-instance-guid>"
  private_endpoint = true
}
```

### Enable worker autoscaling

Add the `cluster-autoscaler` add-on and set `ignore_worker_pool_size_changes = true` on the module.

### Make the cluster fully private

Set `disable_public_endpoint = true` in your `terraform.tfvars` and ensure you have VPN or Direct Link connectivity to the private endpoint.

### Change the worker flavour

Update `worker_machine_type` — a full list of VPC flavours is at  
<https://cloud.ibm.com/docs/openshift?topic=openshift-vpc-flavors>.

## Security Notes

- The IBM Cloud API key is consumed exclusively via the `TF_VAR_ibmcloud_api_key` environment variable — it is never stored in state or source files.
- Terraform state may contain sensitive cluster metadata; store it in a remote backend with server-side encryption (e.g. IBM Cloud Object Storage + Key Protect).
- The default VPC security group is cleaned of all rules and replaced with explicit allow-intra-VPC / allow-all-outbound rules only.
- Network ACLs prepend IBM managed rules, enable full VPC connectivity, and deny all other traffic.
- Container images pulled by the cluster originate from IBM Container Registry over a private endpoint; public internet egress is gated through Public Gateways, not floating IPs.

## Destroy

```bash
terraform destroy
```

> Worker nodes are deleted first; VPC resources are removed only after the cluster is fully gone. The full teardown typically takes **15–20 minutes**.
