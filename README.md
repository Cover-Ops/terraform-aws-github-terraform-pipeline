# Terraform pipeline on GitHub Actions

A CoverOps Marketplace kit. Plan on every pull request, with the plan posted as a comment; apply on main only after a reviewer approves. GitHub signs in to AWS by OIDC, so there are no access keys to leak or rotate. State lives in an encrypted S3 bucket with a lock file. Two parts: a Terraform module for the AWS side and a reusable GitHub Actions workflow. Terraform ≥ 1.10 for the S3 lock file (OpenTofu ≥ 1.10 too); the module itself needs ≥ 1.6. AWS provider 6.x. Apache 2.0.

> Status: **v0.2.0, tested on 2026-11-14**: applied, re-planned with no changes and destroyed on a sandbox AWS account (ap-south-1), nothing left behind. Run `terraform plan` before you apply it to your account.

## What it creates

| Resource | Why | Cost |
|---|---|---|
| GitHub OIDC identity provider (skip if you have one) | AWS trusts GitHub's short-lived tokens; no keys | Free |
| Plan role: `ReadOnlyAccess` or the policies you name, trusted only by pull requests in your repository; can write only the state lock file | Pull requests can see, never change | Free |
| Apply role: the policies you choose, trusted only by jobs in your repository's approved GitHub environment | Changes happen only after a human approves | Free |
| S3 state bucket: encrypted, versioned, private, TLS only, old versions kept 90 days (skip if you have one) | State is safe and recoverable | Under ₹10/month for typical state (estimate) |
| Reusable workflow `.github/workflows/terraform.yml` | fmt, validate, plan + comment on PR; plan + apply on main | GitHub Actions minutes (free for public repos; 2,000 free minutes a month on private repos on GitHub Free) |

**Estimated monthly AWS cost: under ₹10** (estimate, at AWS list prices; S3 storage depends on state size).

## Mandatory tags
Everything the module creates carries `Project`, `Environment`, `Owner`, `CostCentre`, `ManagedBy` and `Kit`.

## Use

**1. AWS side, once per account** (apply from your laptop):

```hcl
module "pipeline" {
  source = "github.com/Cover-Ops/terraform-aws-github-terraform-pipeline?ref=v0.2.0"

  project          = "acme"
  environment      = "production"
  owner            = "platform@acme.example"
  github_repo      = "acme/infra"
  state_key_prefix = "infra/"

  # What may the pipeline change? Nothing is granted by default: name the policies your Terraform needs.
  apply_policy_arns = [
    "arn:aws:iam::aws:policy/AmazonEC2FullAccess",
    "arn:aws:iam::aws:policy/AmazonS3FullAccess",
  ]
  # Or, as a choice you make knowingly: anyone who can merge to main then controls the account.
  # apply_policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"]
}
```

**2. GitHub side.** In the repository's settings, create the environment `production` and add required reviewers. Then point your Terraform at the state bucket:

```hcl
terraform {
  backend "s3" {
    bucket       = "<state_bucket output>"
    key          = "infra/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

and add the workflow ([`examples/basic/.github/workflows/terraform.yml`](examples/basic/.github/workflows/terraform.yml)):

```yaml
jobs:
  terraform:
    uses: Cover-Ops/terraform-aws-github-terraform-pipeline/.github/workflows/terraform.yml@v0.2.0
    with:
      aws-region: ap-south-1
      plan-role-arn: <plan_role_arn output>
      apply-role-arn: <apply_role_arn output>
      working-directory: infra
```

## Inputs (module)

| Name | Description | Default |
|---|---|---|
| `project` | Short product/company name (lowercase, digits, hyphens) | required |
| `environment` | `production`, `staging` or `development` | required |
| `owner` | Team or email that answers for spend | required |
| `cost_centre` | Budget line for the CostCentre tag | `engineering` |
| `github_repo` | The only repository allowed to use the roles, `owner/name` | required |
| `github_environment` | GitHub environment allowed to use the apply role | `production` |
| `apply_policy_arns` | Managed policies for the apply role; nothing by default | required |
| `plan_policy_arns` | Managed policies for the plan role | `null` (`ReadOnlyAccess`) |
| `state_key_prefix` | State keys the roles may use, e.g. `infra/` | `""` (whole bucket) |
| `create_oidc_provider` | Create the GitHub OIDC provider | `true` |
| `state_bucket` | Existing state bucket to use instead of creating one | `null` (create one) |
| `extra_tags` | More tags on everything | `{}` |

## Inputs (workflow)
`aws-region` and the two role ARNs are required; `working-directory` (`.`), `github-environment` (`production`), `terraform-version` (`1.16.1`) and `post-plan-comment` (`true`) are optional. Every action is pinned to a commit SHA, with its version in a comment.

## Outputs
`tags`, `plan_role_arn`, `apply_role_arn`, `oidc_provider_arn`, `state_bucket`.

## Who can run a plan
A plan runs whatever Terraform a pull request contains, with the plan role's read access. So:
- Protect `main`: require a pull request and a review, and require review from code owners for `.github/workflows/` (a `CODEOWNERS` line such as `/.github/ @acme/platform`).
- The plan role trusts pull requests of **this repository only**. Pull requests from forks get no AWS token from GitHub, so their plan fails; that is on purpose.
- Anyone with write access can open a branch and a pull request, so anyone with write access can read what the plan role reads. Name narrower `plan_policy_arns` if that is too much.
- Plans print values not marked `sensitive`, and the workflow posts the plan on the pull request. Mark secrets `sensitive = true`, or set `post-plan-comment: false`.

## Good to know
- The caller workflow must grant `id-token: write`, `contents: read` and `pull-requests: write`, as the example does.
- Pull requests from forks get no AWS token from GitHub, so their plan fails. That is on purpose.
- The approval comes before apply's own plan, so apply runs exactly what main holds after approval. Review the pull request's plan comment before merging.
- `ReadOnlyAccess` lets pull-request plans read most of the account, including object contents in S3. If that is too much, set `plan_policy_arns`.
- Upgrading from 0.1.0 keeps the plan role's ReadOnlyAccess attached (a `moved` block); `apply_policy_arns` must now be set by you.
- One account per module: for staging and production accounts, apply it in each and use one `github_environment` per account (e.g. `staging`, `production`).
- An account can have only one GitHub OIDC provider. If it exists already, set `create_oidc_provider = false`.
- The state bucket is not force-destroyed: `terraform destroy` stops at a non-empty bucket on purpose.

## Support
Open an issue on GitHub. Want Coverops engineers to apply it for you? ₹19,999 + GST per kit, or the fee back if it doesn't apply cleanly: marketplace.coverops.dev.

## Trademarks
Not affiliated with, endorsed by or sponsored by the owners of AWS, Terraform, OpenTofu and GitHub. These names are used only to describe what the kit works with; any trademarks belong to their owners.
