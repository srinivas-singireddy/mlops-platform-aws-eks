# Hand-written IRSA roles moved into the irsa-role module (same AWS objects,
# new state addresses). Without these, Terraform would delete and recreate them.

moved {
  from = aws_iam_role.tempo
  to   = module.tempo_irsa.aws_iam_role.this
}

moved {
  from = aws_iam_role_policy.tempo_s3
  to   = module.tempo_irsa.aws_iam_role_policy.inline["tempo-s3-access"]
}

moved {
  from = aws_iam_role.karpenter_controller
  to   = module.karpenter_controller_irsa.aws_iam_role.this
}

moved {
  from = aws_iam_role_policy_attachment.karpenter_controller
  to   = module.karpenter_controller_irsa.aws_iam_role_policy_attachment.managed["controller"]
}