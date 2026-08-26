variable "region" {
  type    = string
  default = "eu-central-1"
}

variable "aws_profile" {
  type    = string
  default = "mlops-platform"
}

variable "cluster_name" {
  type    = string
  default = "mlops-lab"
}

variable "kubernetes_version" {
  type        = string
  default     = "1.35"
  description = <<-EOT
    Kubernetes minor version for the EKS control plane and managed addons.

    EKS standard support (no extended-support surcharge) as of Nov 2026:
      Standard : 1.35 (until 2027-03), 1.36, 1.37
      Extended : 1.34 from 2026-12-02, 1.33, 1.32 ($0.60/hr vs $0.10/hr)

    Coupled to Karpenter: each k8s minor needs a minimum Karpenter version
    (1.35 -> Karpenter >= 1.9). Check the Karpenter compatibility matrix
    before bumping, and bump apps/karpenter/application.yaml in the same change.
    On ephemeral clusters (destroy/apply workflow) jump directly to any
    supported version — no sequential upgrade needed.
    Ref: https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html
  EOT
}

variable "node_instance_types" {
  type        = list(string)
  default     = ["t3.medium", "t3a.medium"] # Diversify spot pools
  description = "Instance types for managed node group. Multiple types improve spot availability."
}

variable "node_group_min_size" {
  type    = number
  default = 1
}

variable "node_group_max_size" {
  type    = number
  default = 4
}

variable "node_group_desired_size" {
  type    = number
  default = 2
}

variable "cluster_endpoint_public_access_cidrs" {
  type        = list(string)
  default     = ["0.0.0.0/0"]
  description = "CIDRs allowed to reach the Kubernetes API. Lock down for production; open for lab."
}

variable "tempo_traces_bucket" {
  type        = string
  description = "S3 bucket for Tempo trace blocks. Created in the bootstrap root, which uses local state by design — passed as a variable rather than read via remote state so this root stays CI-portable."
  default     = "mlops-tempo-traces-938822141378"
}
