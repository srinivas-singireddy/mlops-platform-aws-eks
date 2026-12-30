provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "mlops-platform"
      Environment = "lab"
      ManagedBy   = "terraform"
      Component   = "network"
    }
  }

}

module "vpc" {
  source = "git::https://github.com/srinivas-singireddy/terraform-aws-mlops-modules.git//modules/eks-vpc?ref=eks-vpc-v1.0.0"

  name                 = var.name
  vpc_cidr             = var.vpc_cidr
  azs                  = var.azs
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs


}
