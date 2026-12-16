variable "region" {
  type    = string
  default = "eu-central-1"
}


variable "letsencrypt_email" {
  type        = string
  description = "Email for Let's Encrypt account registration (cert renewal notices go here)"
  default     = "singireddymail@gmail.com" # Change if you prefer a different one
}


variable "deploy_repo_url" {
  type        = string
  description = "Git URL of the deploy repo that ArgoCD will watch"
  default     = "https://github.com/srinivas-singireddy/mlops-platform-deploy.git"
}

variable "deploy_repo_branch" {
  type        = string
  description = "Branch of the deploy repo to track"
  default     = "main"
}
