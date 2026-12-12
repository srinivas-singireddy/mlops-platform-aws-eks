# Who gets cluster-admin via EKS access entries.
# Explicit list instead of "creator is admin": otherwise whoever runs apply
# (you locally, or the CI apply role) silently decides who can use kubectl.
# Roles come from terraform/bootstrap/github-oidc.tf. The plan role is
# deliberately absent: PR plans never talk to the Kubernetes API.
locals {
  cluster_admin_principals = {
    mlops-admin = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/mlops-admin"
    gha-apply   = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/gha-mlops-apply"
    gha-destroy = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/gha-mlops-destroy"
  }
}