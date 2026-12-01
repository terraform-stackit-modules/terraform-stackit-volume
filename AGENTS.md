# Agent Guidelines

This file provides context and instructions for AI coding agents (Copilot, Cursor, Codex, etc.) working on this repository.

## Project context

This is a Terraform module for [STACKIT](https://www.stackit.de/en/), the cloud platform by Schwarz Group.
It is part of the [terraform-stackit-modules](https://github.com/terraform-stackit-modules) organization, which aims to provide community-maintained, production-grade Terraform modules for STACKIT.

### This module: volume

Creates and manages STACKIT **block volumes** (data disks) and optionally attaches them to
existing servers. This is the DEDICATED module for volume creation — `terraform-stackit-compute`
only *attaches* pre-existing volume IDs and must NOT create volumes (volumes are a module separate
from the instance module).

**Resources managed**
- `stackit_volume` — 0..N block volumes, via `for_each` over `var.volumes`.
- `stackit_server_volume_attach` — optional attachment, via `for_each` over the volumes whose
  `attach_to_server_id` is set, keyed by the SAME stable key as the volume.

**Key inputs** — `project_id` (req), `region`, `labels` (merged into every volume),
`volumes` (map keyed by a stable id):
`{availability_zone (req), name?, size?, source? {type,id}, performance_class?, description?,
labels?, encrypt? (bool), encryption_parameters? {kek_key_id,kek_key_version,kek_keyring_id,service_account,key_payload_base64?},
attach_to_server_id?}`, plus `managed_encryption` (object: create_keyring/keyring_id/keyring_name,
create_service_account/service_account_name/service_account_email, create_role_assignment, key_* settings).

**Outputs** — `volume_ids` (map key→id), `volume_names`, `volumes_encrypted`, `attached_server_ids`, `kms_keyring_id`, `kms_key_ids`, `encryption_service_account_email`.

**Gotchas**
- A volume needs `size` for a bare volume AND for an `image` source; only a `volume`, `snapshot`
  or `backup` source may omit it (STACKIT API: "size is a required option for no source or image
  source"). Validated in `variables.tf`. `size` can only grow, not shrink.
- `source` and `encryption_parameters` are nested single attributes → assign with `= { ... }`,
  never `dynamic {}`.
- `encrypt = true` creates ONE `stackit_kms_key` per volume (for_each over the volume keys) plus a shared
  keyring, service account and `kms.admin` role assignment (count toggles on explicit `create_*` booleans).
  It is mutually exclusive with `encryption_parameters` (variable validation). Cross-variable checks
  use resource `lifecycle.precondition` and `terraform_data` (module supports TF >= 1.4). Tests: `terraform test` (tests/, uses
  `mock_provider`, needs TF >= 1.7).
- Encrypted volumes: the linked SA MUST hold `role = "kms.admin"` on the project via
  `stackit_authorization_project_role_assignment` (needs provider experiment `iam`): the storage
  backend impersonates it to wrap/unwrap the data key (permission `kms.key.version.decrypt`,
  which `kms.reader` does NOT contain). Without it the volume creation fails with
  `STACKIT_KMS_PLUGIN: KMS Error: Access Forbidden`. See `examples/encrypted` (which also declares
  the `experiments = ["iam"]` provider block).
- CREATING that assignment needs the CALLER to hold "IAM Member Admin" on the project
  (iam.member.add): the CI SA must get it out-of-band (Portal / stackit CLI) — 403
  "requester has no permission to edit members" otherwise.
- The volumes map is keyed by a stable identifier reused as the attach key, so `for_each` never
  runs over the created `volume_id` (known-after-apply). Never gate `for_each`/`count` on a
  known-after-apply value.
- `source.type` is validated against `image | volume | snapshot | backup`; validations on
  optional nested attrs use `try()`.

## Repository structure

```
.
├── main.tf                  # Module resources
├── variables.tf             # Input variables (all must be documented)
├── outputs.tf               # Output values (all must be documented)
├── versions.tf              # Terraform and provider version constraints
├── examples/
│   ├── basic/               # Minimal working example (used by Terratest in CI)
│   ├── encrypted/           # Bring-your-own-key (BYOK) example (skipped in CI)
│   └── managed_encryption/  # encrypt = true, one module-managed key per volume (skipped in CI)
├── test/                    # Terratest integration tests (encrypted examples need TERRATEST_RUN_ALL)
├── tests/
│   └── managed_encryption.tftest.hcl  # `terraform test` suite (mock_provider, no credentials)
├── AGENTS.md                # This file
└── .github/
    └── workflows/           # CI/CD pipelines
```

## Coding conventions

- Terraform version: `>= 1.4` (`terraform_data` requires 1.4)
- Provider: `stackitcloud/stackit >= 0.113.0` — do NOT use `hashicorp/stackit`
- All variables must have `description` and `type`
- All outputs must have `description`
- Naming convention: `snake_case` for all resources, variables, and outputs
- No hardcoded values — use variables
- `project_id` is always a required variable of type `string`
- Use `count` only for on/off toggles (`create_keyring`, `create_service_account`, `create_role_assignment`), use `for_each` for resource iteration
- `source` and `encryption_parameters` on `stackit_volume` are `nested_type/single` attributes — use `= {}` syntax, NOT `dynamic {}` blocks

## CI/CD

- `pre-commit` runs `terraform_fmt`, `terraform_validate`, `terraform_docs`, `terraform_tflint` on every PR
- `README.md` is auto-generated by `terraform-docs` — never edit it directly
- Releases are managed by `semantic-release` using conventional commits
- Terratest runs real infrastructure tests against STACKIT — requires `STACKIT_SERVICE_ACCOUNT_KEY` and `STACKIT_PROJECT_ID` secrets

## Commit convention

Follow [Conventional Commits](https://www.conventionalcommits.org/):

- `feat:` new feature
- `fix:` bug fix
- `improvement:` enhancement
- `docs:` documentation
- `refactor:` refactoring
- `test:` tests
- `ci:` CI/CD changes
- `chore:` maintenance (skipped in changelog)

## What to avoid

- Do not edit `README.md` directly
- Do not use `count` for resource iteration — prefer `for_each`
- Do not pin provider versions to an exact version in modules — use `>=`
- Do not commit `.terraform/`, `*.tfstate`, or `*.tfstate.backup`
- Do not add `dynamic` blocks for `nested_type/single` attributes in the STACKIT provider

## Inspiration Note
Inspired by the excellent work of the [terraform-aws-modules](https://github.com/terraform-aws-modules) open-source project and its community.
