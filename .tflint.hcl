# tflint config for all Terraform roots. Bundled terraform ruleset only;
# the AWS ruleset plugin (instance types, etc.) is a possible later addition.
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}