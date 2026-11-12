# Roles and state bucket for acme/infra's pipeline into the production account.
# Apply this once from your laptop; then the pipeline takes over.
locals {
  project     = "acme"
  environment = "production"
  owner       = "platform@acme.example"
}

provider "aws" {
  region = "ap-south-1"

  default_tags {
    tags = {
      Project     = local.project
      Environment = local.environment
      Owner       = local.owner
      CostCentre  = "engineering"
      ManagedBy   = "terraform"
    }
  }
}

module "pipeline" {
  source = "../.."
  # After publishing: source = "github.com/Cover-Ops/terraform-aws-github-terraform-pipeline?ref=v0.1.0"

  project     = local.project
  environment = local.environment
  owner       = local.owner
  github_repo = "acme/infra"

  # Broad, to start. Narrow it to the services your Terraform manages.
  apply_policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"]
}

output "plan_role_arn" {
  value = module.pipeline.plan_role_arn
}

output "apply_role_arn" {
  value = module.pipeline.apply_role_arn
}

output "state_bucket" {
  value = module.pipeline.state_bucket
}
