variable "project" {
  description = "Short name of the product or company, used in names and the Project tag (lowercase, digits, hyphens)."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}$", var.project))
    error_message = "Use 2-31 characters: lowercase letters, digits and hyphens, starting with a letter."
  }
}

variable "environment" {
  description = "Which environment this account is: production, staging or development."
  type        = string
  validation {
    condition     = contains(["production", "staging", "development"], var.environment)
    error_message = "Use production, staging or development."
  }
}

variable "owner" {
  description = "Who answers for spend in this account: a team or a person's email. Goes in the Owner tag."
  type        = string
}

variable "cost_centre" {
  description = "Cost centre or budget line for the CostCentre tag, e.g. engineering."
  type        = string
  default     = "engineering"
}

variable "github_repo" {
  description = "The only GitHub repository allowed to use the roles, as owner/name, e.g. acme/infra."
  type        = string
  validation {
    condition     = can(regex("^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$", var.github_repo))
    error_message = "Use owner/name, e.g. acme/infra."
  }
}

variable "github_environment" {
  description = "The GitHub environment whose jobs may use the apply role. Give it required reviewers in the repository settings."
  type        = string
  default     = "production"
}

variable "apply_policy_arns" {
  description = "Managed policies for the apply role: what your Terraform is allowed to change. Keep it as narrow as your code allows."
  type        = list(string)
  validation {
    condition     = length(var.apply_policy_arns) > 0
    error_message = "Give at least one policy ARN."
  }
}

variable "create_oidc_provider" {
  description = "Create the GitHub OIDC provider. Set false if the account already has one for token.actions.githubusercontent.com."
  type        = bool
  default     = true
}

variable "state_bucket" {
  description = "Name of an existing S3 bucket for Terraform state. Leave null to create an encrypted, versioned, private one."
  type        = string
  default     = null
}

variable "extra_tags" {
  description = "More tags to add to everything this kit creates."
  type        = map(string)
  default     = {}
}
