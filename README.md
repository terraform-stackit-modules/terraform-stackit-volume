<!-- BEGIN_TF_DOCS -->
# Terraform STACKIT Volume module

Terraform module which creates and manages [STACKIT block volumes](https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/volume) (data disks) on [STACKIT](https://www.stackit.de/en/), and optionally attaches them to existing servers.

This module is the dedicated home for volume **creation** — the `terraform-stackit-compute` module stays focused on the server and only *attaches* pre-existing volume IDs.

[![Terraform Registry](https://img.shields.io/github/v/release/terraform-stackit-modules/terraform-stackit-volume?label=registry&color=7B42BC&logo=terraform&logoColor=white&style=flat)](https://registry.terraform.io/modules/terraform-stackit-modules/volume/stackit/latest)
[![OpenTofu Registry](https://img.shields.io/badge/OpenTofu-Registry-FF643B?style=flat&logo=opentofu&logoColor=white)](https://registry.opentofu.org/modules/terraform-stackit-modules/volume/stackit/latest)
[![License](https://img.shields.io/github/license/terraform-stackit-modules/terraform-stackit-volume)](./LICENSE)

This repository is not from the official STACKIT organization.

## Usage

```hcl
module "volume" {
  source  = "terraform-stackit-modules/volume/stackit"
  version = ">= 1.0.0"

  project_id = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

  volumes = {
    # A bare, sized data volume.
    data = {
      availability_zone = "eu01-1"
      name              = "app-data"
      size              = 50
      performance_class = "storage_premium_perf6"
    }

    # A volume created from an image source (an image source still needs `size`).
    from_image = {
      availability_zone = "eu01-1"
      name              = "app-from-image"
      size              = 20
      source = {
        type = "image"
        id   = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
      }
    }

    # A volume that is also attached to an existing server.
    attached = {
      availability_zone   = "eu01-1"
      name                = "app-extra"
      size                = 20
      attach_to_server_id = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
    }
  }

  labels = {
    managed_by = "terraform"
  }
}
```

## Encrypted volumes

> The module needs Terraform >= 1.4. The bundled `terraform test` suite (`tests/`) uses `mock_provider` and needs Terraform >= 1.7.

Two modes are available per volume. They are mutually exclusive (validated).

### Managed encryption (`encrypt = true`)

The module creates **one KMS key per encrypted volume** (keyed by the volume key), in a
shared keyring, with a shared service account that holds `kms.admin` on the project.
Keyring, service account and role assignment can each be replaced by existing ones via
`managed_encryption` (`create_keyring`/`keyring_id`, `create_service_account`/`service_account_email`,
`create_role_assignment`).

```hcl
volumes = {
  secure_a = { availability_zone = "eu01-1", size = 20, encrypt = true }
  secure_b = { availability_zone = "eu01-1", size = 20, encrypt = true } # a second, separate key
}
```

### Bring your own key (`encryption_parameters`)

```hcl
volumes = {
  secure = {
    availability_zone = "eu01-1"
    size              = 20
    encryption_parameters = {
      kek_key_id      = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
      kek_key_version = 1
      kek_keyring_id  = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
      service_account = "sa@sa.stackit.cloud"
    }
  }
}
```

### Prerequisites

**The linked service account must hold the `kms.admin` role on the project.** The storage
backend impersonates it to wrap/unwrap the volume's data key, which needs the
`kms.key.version.decrypt` permission. The `kms.reader` role does NOT contain it. Without the
assignment, volume creation fails with `STACKIT_KMS_PLUGIN: KMS Error: Access Forbidden`.

- In managed mode the module creates the assignment (`stackit_authorization_project_role_assignment`).
  This needs the provider experiment `provider "stackit" { experiments = ["iam"] }`.
- In BYOK mode, grant the role yourself (see the [`encrypted`](./examples/encrypted) example).
- Creating the assignment requires the *caller* (for CI, the CI service account) to hold the
  **IAM Member Admin** role on the project (permission `iam.member.add`). A service account
  cannot grant itself this permission: grant it out-of-band via the STACKIT Portal
  (IAM & management > Access) or the stackit CLI.

## Notes

- A volume needs a `size` in every case EXCEPT when created from a `volume`, `snapshot` or
  `backup` source (those carry their own size). A `size` is still required for a bare volume AND
  for an `image` source — the STACKIT API rejects an image source without `size`. `size` can
  only be updated to a **larger** value.
- The `volumes` map is keyed by a **stable identifier**, which is reused as the attachment key.
  This keeps `for_each` off the created `volume_id` (known-after-apply) when attaching.
- `attach_to_server_id` is optional per volume — omit it to create a volume without attaching it.
- `encryption_parameters` are only present in state after creation; they are not returned by
  imports or the data source.

## Examples

- [`basic`](./examples/basic) — minimal, self-contained example (requires only `project_id`).
- [`encrypted`](./examples/encrypted): bring your own key (BYOK), using the published
  `terraform-stackit-kms`, `terraform-stackit-service-account` and `terraform-stackit-authorization` modules.
- [`managed_encryption`](./examples/managed\_encryption): `encrypt = true` on two volumes, creating two keys.

<!-- markdownlint-disable MD001 -->
### Contributing

This module follows the conventions of the `terraform-stackit-modules` organization. Before opening a PR:

1. [Install pre-commit](https://pre-commit.com/#install) and run `pre-commit install`.
2. Install the required tools: [tflint](https://github.com/terraform-linters/tflint), [tfsec](https://aquasecurity.github.io/tfsec/), [terraform-docs](https://github.com/terraform-docs/terraform-docs), [golang](https://go.dev/doc/install), [coreutils](https://www.gnu.org/software/coreutils/).
3. Run the checks: `pre-commit run -a`.

**Do not manually edit `README.md`** — it is generated by `terraform-docs` from this file and the module's inputs/outputs.

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.4 |
| <a name="requirement_stackit"></a> [stackit](#requirement\_stackit) | >= 0.113.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_stackit"></a> [stackit](#provider\_stackit) | >= 0.113.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [stackit_authorization_project_role_assignment.this](https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/authorization_project_role_assignment) | resource |
| [stackit_kms_key.this](https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/kms_key) | resource |
| [stackit_kms_keyring.this](https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/kms_keyring) | resource |
| [stackit_server_volume_attach.this](https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/server_volume_attach) | resource |
| [stackit_service_account.this](https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/service_account) | resource |
| [stackit_volume.this](https://registry.terraform.io/providers/stackitcloud/stackit/latest/docs/resources/volume) | resource |
| [terraform_data.encryption_checks](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | STACKIT project ID in which the volumes are created. | `string` | n/a | yes |
| <a name="input_labels"></a> [labels](#input\_labels) | Key-value string pairs applied to every volume (merged with per-volume labels). | `map(string)` | `{}` | no |
| <a name="input_managed_encryption"></a> [managed\_encryption](#input\_managed\_encryption) | Settings for module-managed encryption, used only by volumes with `encrypt = true`.<br/>One KMS key is created per such volume; the keyring and service account are shared.<br/>Nothing is created when no volume sets `encrypt = true`. All gating uses explicit booleans.<br/>  - `create_keyring`          : create a keyring (default true). If false, set `keyring_id`.<br/>  - `keyring_id`              : existing keyring ID, used when `create_keyring = false`.<br/>  - `keyring_name`            : display name of the created keyring.<br/>  - `keyring_description`     : description of the created keyring.<br/>  - `create_service_account`  : create the service account linked to the keys (default true). If false, set `service_account_email`.<br/>  - `service_account_name`    : name of the created service account (max 20 characters).<br/>  - `service_account_email`   : existing service account email, used when `create_service_account = false`.<br/>  - `create_role_assignment`  : grant `kms.admin` on the project to the service account (default true; needs provider experiment `iam`<br/>                                and the caller must hold IAM Member Admin). Set false if the role is granted elsewhere.<br/>                                Note: kms.admin is project-wide, so the service account gains admin over every key in the project.<br/>  - `key_name_prefix`         : prefix of the key display name; the display name is `<prefix><volume key>`.<br/>  - `key_description`         : description of the created keys.<br/>  - `key_algorithm`, `key_purpose`, `key_protection` : key settings. | <pre>object({<br/>    create_keyring         = optional(bool, true)<br/>    keyring_id             = optional(string)<br/>    keyring_name           = optional(string, "volumes-keyring")<br/>    keyring_description    = optional(string, "Keyring for module-managed volume encryption")<br/>    create_service_account = optional(bool, true)<br/>    service_account_name   = optional(string, "volume-encryption-sa")<br/>    service_account_email  = optional(string)<br/>    create_role_assignment = optional(bool, true)<br/>    key_name_prefix        = optional(string, "")<br/>    key_description        = optional(string, "Key-encryption-key of a block volume")<br/>    key_algorithm          = optional(string, "aes_256_gcm")<br/>    key_purpose            = optional(string, "symmetric_encrypt_decrypt")<br/>    key_protection         = optional(string, "software")<br/>  })</pre> | `{}` | no |
| <a name="input_region"></a> [region](#input\_region) | The resource region. If not defined, the provider region is used. | `string` | `null` | no |
| <a name="input_volumes"></a> [volumes](#input\_volumes) | Map of block volumes to create, keyed by a STABLE identifier (used as the attachment key too,<br/>so `for_each` never runs over a known-after-apply value). Each value:<br/>  - `availability_zone`     (required) : AZ of the volume, e.g. `eu01-1`.<br/>  - `name`                             : the volume name.<br/>  - `size`                             : size in GB. Either `size` OR `source` must be provided.<br/>                                         Can only be resized to a LARGER value.<br/>  - `source`                           : create the volume from a source instead of a bare size:<br/>                                         `{ type = "image"|"volume"|"snapshot"|"backup", id = "<source-id>" }`.<br/>  - `performance_class`                : BlockStorage performance class (service plan).<br/>  - `description`                      : free-text description.<br/>  - `labels`                           : per-volume labels (merged over `var.labels`).<br/>  - `encryption_parameters`            : STACKIT-KMS encryption<br/>                                         `{ kek_key_id, kek_key_version, kek_keyring_id, service_account, key_payload_base64? }`.<br/>  - `encrypt`                          : if true, the module creates ONE dedicated KMS key for this volume<br/>                                         (keyed by the volume key) and encrypts the volume with it. See<br/>                                         `var.managed_encryption`. Mutually exclusive with `encryption_parameters`.<br/>  - `attach_to_server_id`              : if set, also attach this volume to that existing server ID. | <pre>map(object({<br/>    availability_zone = string<br/>    name              = optional(string)<br/>    size              = optional(number)<br/>    source = optional(object({<br/>      type = string<br/>      id   = string<br/>    }))<br/>    performance_class = optional(string)<br/>    description       = optional(string)<br/>    labels            = optional(map(string), {})<br/>    encryption_parameters = optional(object({<br/>      kek_key_id         = string<br/>      kek_key_version    = number<br/>      kek_keyring_id     = string<br/>      service_account    = string<br/>      key_payload_base64 = optional(string)<br/>    }))<br/>    encrypt             = optional(bool, false)<br/>    attach_to_server_id = optional(string)<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_attached_server_ids"></a> [attached\_server\_ids](#output\_attached\_server\_ids) | Map of volume key to the server ID it is attached to (only volumes with attach\_to\_server\_id). |
| <a name="output_encryption_service_account_email"></a> [encryption\_service\_account\_email](#output\_encryption\_service\_account\_email) | Email of the service account linked to the module-managed keys (created or provided). Null when no volume sets encrypt = true. |
| <a name="output_kms_key_ids"></a> [kms\_key\_ids](#output\_kms\_key\_ids) | Map of volume key to the ID of the KMS key created by the module (only volumes with encrypt = true). |
| <a name="output_kms_keyring_id"></a> [kms\_keyring\_id](#output\_kms\_keyring\_id) | ID of the keyring used for module-managed encryption (created or provided). Null when no volume sets encrypt = true. |
| <a name="output_volume_ids"></a> [volume\_ids](#output\_volume\_ids) | Map of volume key to created volume ID. |
| <a name="output_volume_names"></a> [volume\_names](#output\_volume\_names) | Map of volume key to volume name. |
| <a name="output_volumes_encrypted"></a> [volumes\_encrypted](#output\_volumes\_encrypted) | Map of volume key to whether the volume is encrypted. |
<!-- END_TF_DOCS -->
