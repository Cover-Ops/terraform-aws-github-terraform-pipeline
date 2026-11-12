output "tags" {
  description = "The mandatory tags on everything this kit creates."
  value       = local.tags
}

output "plan_role_arn" {
  description = "Role for pull-request plans. Pass it to the workflow as plan-role-arn."
  value       = aws_iam_role.this["plan"].arn
}

output "apply_role_arn" {
  description = "Role for approved applies on main. Pass it to the workflow as apply-role-arn."
  value       = aws_iam_role.this["apply"].arn
}

output "oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider the roles trust."
  value       = local.oidc_provider_arn
}

output "state_bucket" {
  description = "S3 bucket for Terraform state. Use it in your backend block."
  value       = local.state_bucket
}
