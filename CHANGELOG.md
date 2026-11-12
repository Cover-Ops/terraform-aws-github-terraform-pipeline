# Changelog

Semantic versions. Every release lists its sandbox test result.

## 0.1.0 (2026-11-10)
- First release: GitHub OIDC provider (optional), a read-only plan role for pull requests and an apply role for one GitHub environment, an optional encrypted, versioned, private state bucket, and a reusable workflow (fmt, validate, plan with a PR comment; apply on main after approval).
- Mandatory tags on everything: Project, Environment, Owner, CostCentre, ManagedBy, Kit.
- Sandbox test: **passed 2026-11-12** (AWS ap-south-1: apply, re-plan with no changes, destroy, nothing left).
