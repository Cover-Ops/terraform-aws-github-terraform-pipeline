# CoverOps Marketplace kit: Terraform pipeline on GitHub Actions.
# GitHub signs in to AWS by OIDC (no access keys). Two roles: a read-only
# plan role for pull requests, and an apply role only a job in the approved
# GitHub environment can use. State lives in S3 with a lock file. Apache 2.0.

data "aws_caller_identity" "this" {}
data "aws_partition" "this" {}

locals {
  tags = merge(var.extra_tags, {
    Project     = var.project
    Environment = var.environment
    Owner       = var.owner
    CostCentre  = var.cost_centre
    ManagedBy   = "terraform"
    Kit         = "coverops/github-terraform-pipeline"
  })
  name     = "${var.project}-${var.environment}"
  oidc_url = "https://token.actions.githubusercontent.com"

  oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : data.aws_iam_openid_connect_provider.github[0].arn
  state_bucket      = var.state_bucket == null ? aws_s3_bucket.state[0].id : var.state_bucket
  state_bucket_arn  = "arn:${data.aws_partition.this.partition}:s3:::${local.state_bucket}"
  state_objects     = "${local.state_bucket_arn}/${var.state_key_prefix}*"
  plan_policy_arns  = var.plan_policy_arns != null ? var.plan_policy_arns : ["arn:${data.aws_partition.this.partition}:iam::aws:policy/ReadOnlyAccess"]

  # GitHub's subject claim: who is asking.
  subjects = {
    plan  = "repo:${var.github_repo}:pull_request"
    apply = "repo:${var.github_repo}:environment:${var.github_environment}"
  }
}

# --- GitHub OIDC provider --------------------------------------------------

resource "aws_iam_openid_connect_provider" "github" {
  count          = var.create_oidc_provider ? 1 : 0
  url            = local.oidc_url
  client_id_list = ["sts.amazonaws.com"]
  tags           = local.tags
}

data "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 0 : 1
  url   = local.oidc_url
}

# --- Roles -----------------------------------------------------------------

data "aws_iam_policy_document" "trust" {
  for_each = local.subjects

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [each.value]
    }
  }
}

resource "aws_iam_role" "this" {
  for_each           = local.subjects
  name               = "${local.name}-terraform-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.trust[each.key].json
  tags               = local.tags
}

# Plan reads what you allow (ReadOnlyAccess unless you name narrower policies); apply changes what you allow.
resource "aws_iam_role_policy_attachment" "plan" {
  for_each   = toset(local.plan_policy_arns)
  role       = aws_iam_role.this["plan"].name
  policy_arn = each.value
}

# 0.1.0 attached ReadOnlyAccess as a single resource: keep it attached across the upgrade.
moved {
  from = aws_iam_role_policy_attachment.plan
  to   = aws_iam_role_policy_attachment.plan["arn:aws:iam::aws:policy/ReadOnlyAccess"]
}

resource "aws_iam_role_policy_attachment" "apply" {
  for_each   = toset(var.apply_policy_arns)
  role       = aws_iam_role.this["apply"].name
  policy_arn = each.value
}

data "aws_iam_policy_document" "state" {
  for_each = local.subjects

  statement {
    actions   = ["s3:ListBucket"]
    resources = [local.state_bucket_arn]
    dynamic "condition" {
      for_each = var.state_key_prefix == "" ? [] : [1]
      content {
        test     = "StringLike"
        variable = "s3:prefix"
        values   = ["${var.state_key_prefix}*"]
      }
    }
  }
  statement {
    actions   = ["s3:GetObject"]
    resources = [local.state_objects]
  }
  # Plan only takes and releases the lock; apply also writes state.
  statement {
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = [each.key == "plan" ? "${local.state_objects}.tflock" : local.state_objects]
  }
}

resource "aws_iam_role_policy" "state" {
  for_each = local.subjects
  name     = "terraform-state"
  role     = aws_iam_role.this[each.key].id
  policy   = data.aws_iam_policy_document.state[each.key].json
}

# --- State bucket (optional, on by default) --------------------------------

resource "aws_s3_bucket" "state" {
  count         = var.state_bucket == null ? 1 : 0
  bucket        = "${local.name}-state-${data.aws_caller_identity.this.account_id}"
  force_destroy = false
  tags          = local.tags
}

resource "aws_s3_bucket_public_access_block" "state" {
  count                   = var.state_bucket == null ? 1 : 0
  bucket                  = aws_s3_bucket.state[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  count  = var.state_bucket == null ? 1 : 0
  bucket = aws_s3_bucket.state[0].id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "state" {
  count  = var.state_bucket == null ? 1 : 0
  bucket = aws_s3_bucket.state[0].id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  count  = var.state_bucket == null ? 1 : 0
  bucket = aws_s3_bucket.state[0].id
  rule {
    id     = "old-state-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

resource "aws_s3_bucket_policy" "state" {
  count  = var.state_bucket == null ? 1 : 0
  bucket = aws_s3_bucket.state[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.state[0].arn, "${aws_s3_bucket.state[0].arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })
  depends_on = [aws_s3_bucket_public_access_block.state]
}
