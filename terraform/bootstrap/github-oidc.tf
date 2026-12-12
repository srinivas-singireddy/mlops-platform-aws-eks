# GitHub Actions OIDC — keyless AWS access for CI.
# Applied locally only (bootstrap keeps local state; CI cannot reach it).
# Trust relies on a customized sub claim (repo + context + job_workflow_ref),
# set per repo via:  gh api -X PUT repos/<repo>/actions/oidc/customization/sub
# Without that customization none of these roles can be assumed.

locals {
  gh_repo = "srinivas-singireddy/mlops-platform-aws-eks"
  gh_wf   = "${local.gh_repo}/.github/workflows"

  gha_roles = {
    plan = {
      sub    = "repo:${local.gh_repo}:pull_request:job_workflow_ref:${local.gh_wf}/terraform-pr.yml@refs/pull/*/merge"
      policy = "arn:aws:iam::aws:policy/ReadOnlyAccess"
    }
    apply = {
      sub    = "repo:${local.gh_repo}:environment:production:job_workflow_ref:${local.gh_wf}/rebuild.yml@refs/heads/main"
      policy = "arn:aws:iam::aws:policy/AdministratorAccess"
    }
    destroy = {
      sub    = "repo:${local.gh_repo}:environment:teardown:job_workflow_ref:${local.gh_wf}/destroy.yml@refs/heads/main"
      policy = "arn:aws:iam::aws:policy/AdministratorAccess"
    }
  }
}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "gha_trust" {
  for_each = local.gha_roles

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [each.value.sub]
    }
  }
}

resource "aws_iam_role" "gha" {
  for_each = local.gha_roles

  name                 = "gha-mlops-${each.key}"
  assume_role_policy   = data.aws_iam_policy_document.gha_trust[each.key].json
  max_session_duration = 7200
}

resource "aws_iam_role_policy_attachment" "gha" {
  for_each = local.gha_roles

  role       = aws_iam_role.gha[each.key].name
  policy_arn = each.value.policy
}

output "gha_role_arns" {
  description = "Role ARNs for the GitHub Actions workflows (aws-actions/configure-aws-credentials role-to-assume)"
  value       = { for k, r in aws_iam_role.gha : k => r.arn }
}