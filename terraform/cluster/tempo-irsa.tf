# ─────────────────────────────────────────────────────────────
# Tempo IRSA — one role, scoped to the traces bucket only
# Lives here (not bootstrap) because the trust policy depends on
# the EKS cluster OIDC provider, which is recreated every apply.
# The bucket it points at, however, is durable and lives in bootstrap.
# ─────────────────────────────────────────────────────────────

module "tempo_irsa" {
  source = "git::https://github.com/srinivas-singireddy/terraform-aws-mlops-modules.git//modules/irsa-role?ref=irsa-role-v1.0.0"

  name              = "tempo-${var.cluster_name}"
  oidc_provider_arn = module.eks.oidc_provider_arn
  namespace         = "monitoring"
  service_account   = "tempo"

  inline_policies = { "tempo-s3-access" = data.aws_iam_policy_document.tempo_s3.json }

  tags = {
    Project   = "mlops-platform"
    Phase     = "1"
    Component = "tempo"
  }
}

data "aws_iam_policy_document" "tempo_s3" {
  statement {
    effect  = "Allow"
    actions = ["s3:ListBucket"]
    resources = [
      "arn:aws:s3:::${var.tempo_traces_bucket}"
    ]
  }

  statement {
    effect  = "Allow"
    actions = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = [
      "arn:aws:s3:::${var.tempo_traces_bucket}/*"
    ]
  }
}

output "tempo_role_arn" {
  value       = module.tempo_irsa.role_arn
  description = "IRSA role ARN for Tempo's service account annotation"
}