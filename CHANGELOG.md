# Changelog

Semantic versions. Every release lists its sandbox test result.

## 0.2.0 (2026-11-14)
- Grants nothing by default: the copy block names narrow apply policies and leaves AdministratorAccess as a commented, explicit choice.
- `plan_policy_arns`: replace the plan role's ReadOnlyAccess with narrower policies. `state_key_prefix`: limit both roles to their own state keys.
- Every action in the workflow pinned to a commit SHA (checkout v5.1.0, setup-terraform v3.1.2, configure-aws-credentials v5.1.1); `post-plan-comment` input to keep plans out of comments.
- README: who can run a plan, branch protection and code owners for workflows.
- Sandbox test: pending.

## 0.1.0 (2026-11-10)
- First release: GitHub OIDC provider (optional), a read-only plan role for pull requests and an apply role for one GitHub environment, an optional encrypted, versioned, private state bucket, and a reusable workflow (fmt, validate, plan with a PR comment; apply on main after approval).
- Mandatory tags on everything: Project, Environment, Owner, CostCentre, ManagedBy, Kit.
- Sandbox test: **passed 2026-11-12** (AWS ap-south-1: apply, re-plan with no changes, destroy, nothing left).
