# AGENTS.md

Guidance for AI coding agents working in this repository. Human contributors should read [CONTRIBUTING.md](CONTRIBUTING.md) as well; everything there applies to agent-assisted changes too.

## Project

A Terraform module that sets up [Datadog Storage Management](https://docs.datadoghq.com/infrastructure/storage_management/azure_blob_storage/) for Azure Blob Storage. For each storage account it creates an inventory container, a daily Blob Inventory policy, a role assignment for the Datadog App Registration, and the matching Datadog inventory configuration.

- Module root: `main.tf`, `data.tf`, `variables.tf`, `outputs.tf`, `versions.tf`
- Examples: `examples/basic`, `examples/multi-subscription`, `examples/with-access-logs`
- CI: `.github/workflows/ci.yml`

## Checks to run before proposing a change

```sh
terraform fmt -check -recursive
terraform init -backend=false -input=false && terraform validate
for example in examples/*/; do
  terraform -chdir="$example" init -backend=false -input=false
  terraform -chdir="$example" validate
done
```

These are the same checks CI runs. Do not run `terraform apply` against real Azure subscriptions or Datadog organizations.

## Conventions

- Keep the minimum provider versions in `versions.tf` unless a change needs a newer one, and say why in the PR.
- When you add or change a variable, output or behavior, update `README.md` (the Variables, Outputs and Resources Created sections) in the same change.
- Start new `.tf` files with the two-line license header used in the existing files.
- Pin GitHub Actions to a full-length commit SHA with the version in a comment. The repository requires it.
- Remember the Limitations in `README.md`: the module replaces existing blob inventory rules, and, when retention is on, existing lifecycle rules. Do not widen what it overwrites.

## Git Conventions

- **Commit messages:** Do NOT include co-authoring information from coding agents (i.e. avoid "Co-Authored-By: Claude" attribution)
- **Pull requests:** Do NOT add "Generated with Claude Code" or similar footers — keep PR descriptions focused on the technical changes
- Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) for commit messages and PR titles (`feat:`, `fix:`, `docs:`, `chore:`, `ci:`).
- Commits must be signed.
