variable "project_id" {
  description = "STACKIT project ID in which the volumes are created."
  type        = string
}

variable "region" {
  description = "The resource region. If not defined, the provider region is used."
  type        = string
  default     = null
}

variable "labels" {
  description = "Key-value string pairs applied to every volume (merged with per-volume labels)."
  type        = map(string)
  default     = {}
}

variable "volumes" {
  description = <<-EOT
    Map of block volumes to create, keyed by a STABLE identifier (used as the attachment key too,
    so `for_each` never runs over a known-after-apply value). Each value:
      - `availability_zone`     (required) : AZ of the volume, e.g. `eu01-1`.
      - `name`                             : the volume name.
      - `size`                             : size in GB. Either `size` OR `source` must be provided.
                                             Can only be resized to a LARGER value.
      - `source`                           : create the volume from a source instead of a bare size:
                                             `{ type = "image"|"volume"|"snapshot"|"backup", id = "<source-id>" }`.
      - `performance_class`                : BlockStorage performance class (service plan).
      - `description`                      : free-text description.
      - `labels`                           : per-volume labels (merged over `var.labels`).
      - `encryption_parameters`            : STACKIT-KMS encryption
                                             `{ kek_key_id, kek_key_version, kek_keyring_id, service_account, key_payload_base64? }`.
      - `encrypt`                          : if true, the module creates ONE dedicated KMS key for this volume
                                             (keyed by the volume key) and encrypts the volume with it. See
                                             `var.managed_encryption`. Mutually exclusive with `encryption_parameters`.
      - `attach_to_server_id`              : if set, also attach this volume to that existing server ID.
  EOT
  type = map(object({
    availability_zone = string
    name              = optional(string)
    size              = optional(number)
    source = optional(object({
      type = string
      id   = string
    }))
    performance_class = optional(string)
    description       = optional(string)
    labels            = optional(map(string), {})
    encryption_parameters = optional(object({
      kek_key_id         = string
      kek_key_version    = number
      kek_keyring_id     = string
      service_account    = string
      key_payload_base64 = optional(string)
    }))
    encrypt             = optional(bool, false)
    attach_to_server_id = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for v in values(var.volumes) :
      # `size` is required unless the source carries its own size (volume/snapshot/backup).
      # An `image` source still needs an explicit `size` (STACKIT API: "size is a
      # required option for no source or image source").
      v.size != null || contains(["volume", "snapshot", "backup"], try(v.source.type, ""))
    ])
    error_message = "Each volume must set `size` (required for no source and for an `image` source; a `volume`, `snapshot` or `backup` source may omit it)."
  }

  validation {
    condition = alltrue([
      for v in values(var.volumes) :
      v.source == null || contains(["image", "volume", "snapshot", "backup"], try(v.source.type, ""))
    ])
    error_message = "volumes[*].source.type must be one of: image, volume, snapshot, backup."
  }

  validation {
    condition = alltrue([
      for v in values(var.volumes) :
      !(v.encrypt && v.encryption_parameters != null)
    ])
    error_message = "volumes[*].encrypt = true (module-managed key) and volumes[*].encryption_parameters (bring your own key) are mutually exclusive: set only one of them per volume."
  }
}

variable "managed_encryption" {
  description = <<-EOT
    Settings for module-managed encryption, used only by volumes with `encrypt = true`.
    One KMS key is created per such volume; the keyring and service account are shared.
    Nothing is created when no volume sets `encrypt = true`. All gating uses explicit booleans.
      - `create_keyring`          : create a keyring (default true). If false, set `keyring_id`.
      - `keyring_id`              : existing keyring ID, used when `create_keyring = false`.
      - `keyring_name`            : display name of the created keyring.
      - `keyring_description`     : description of the created keyring.
      - `create_service_account`  : create the service account linked to the keys (default true). If false, set `service_account_email`.
      - `service_account_name`    : name of the created service account (max 20 characters).
      - `service_account_email`   : existing service account email, used when `create_service_account = false`.
      - `create_role_assignment`  : grant `kms.admin` on the project to the service account (default true; needs provider experiment `iam`
                                    and the caller must hold IAM Member Admin). Set false if the role is granted elsewhere.
                                    Note: kms.admin is project-wide, so the service account gains admin over every key in the project.
      - `key_name_prefix`         : prefix of the key display name; the display name is `<prefix><volume key>`.
      - `key_description`         : description of the created keys.
      - `key_algorithm`, `key_purpose`, `key_protection` : key settings.
  EOT
  type = object({
    create_keyring         = optional(bool, true)
    keyring_id             = optional(string)
    keyring_name           = optional(string, "volumes-keyring")
    keyring_description    = optional(string, "Keyring for module-managed volume encryption")
    create_service_account = optional(bool, true)
    service_account_name   = optional(string, "volume-encryption-sa")
    service_account_email  = optional(string)
    create_role_assignment = optional(bool, true)
    key_name_prefix        = optional(string, "")
    key_description        = optional(string, "Key-encryption-key of a block volume")
    key_algorithm          = optional(string, "aes_256_gcm")
    key_purpose            = optional(string, "symmetric_encrypt_decrypt")
    key_protection         = optional(string, "software")
  })
  default = {}

  validation {
    condition     = !var.managed_encryption.create_service_account || length(var.managed_encryption.service_account_name) <= 20
    error_message = "managed_encryption.service_account_name must be at most 20 characters."
  }
}
