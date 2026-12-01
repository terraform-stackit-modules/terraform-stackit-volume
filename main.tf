locals {
  # Known at plan time: derived from the input map only.
  encrypted_volumes = { for k, v in var.volumes : k => v if v.encrypt }
  any_encrypt       = length(local.encrypted_volumes) > 0

  create_keyring         = local.any_encrypt && var.managed_encryption.create_keyring
  create_service_account = local.any_encrypt && var.managed_encryption.create_service_account
  create_role_assignment = local.any_encrypt && var.managed_encryption.create_role_assignment

  keyring_id = local.create_keyring ? stackit_kms_keyring.this[0].keyring_id : var.managed_encryption.keyring_id
  service_account_email = (
    local.create_service_account ? stackit_service_account.this[0].email : var.managed_encryption.service_account_email
  )

  # Referencing the role assignment orders only encrypted volumes after it (the value equals the email).
  volume_service_account = (
    local.create_role_assignment ? stackit_authorization_project_role_assignment.this[0].subject : local.service_account_email
  )

  # Effective encryption per volume: module-managed key when `encrypt`, else the user's BYOK parameters.
  encryption_parameters = {
    for k, v in var.volumes : k => v.encrypt ? {
      kek_key_id = stackit_kms_key.this[k].key_id
      # The provider's stackit_kms_key exposes no version attribute; a new key always starts at version 1.
      # Rotation of the key is therefore not reflected here.
      kek_key_version    = 1
      kek_keyring_id     = local.keyring_id
      service_account    = local.volume_service_account
      key_payload_base64 = null
    } : v.encryption_parameters
  }
}

# Module-managed encryption (only when at least one volume sets `encrypt = true`).
resource "stackit_kms_keyring" "this" {
  count = local.create_keyring ? 1 : 0

  project_id   = var.project_id
  region       = var.region
  display_name = var.managed_encryption.keyring_name
  description  = var.managed_encryption.keyring_description
}

resource "stackit_service_account" "this" {
  count = local.create_service_account ? 1 : 0

  project_id = var.project_id
  name       = var.managed_encryption.service_account_name
}

# The storage backend impersonates the service account to wrap/unwrap the data key:
# it needs kms.admin (kms.reader lacks kms.key.version.decrypt). Requires provider experiment "iam".
resource "stackit_authorization_project_role_assignment" "this" {
  count = local.create_role_assignment ? 1 : 0

  resource_id = var.project_id
  role        = "kms.admin"
  subject     = local.service_account_email

  depends_on = [terraform_data.encryption_checks]
}

# Single place for cross-variable checks; resources that need the checked values depend on it.
resource "terraform_data" "encryption_checks" {
  count = local.any_encrypt ? 1 : 0

  lifecycle {
    precondition {
      condition     = var.managed_encryption.create_keyring || var.managed_encryption.keyring_id != null
      error_message = "managed_encryption.keyring_id is required when create_keyring = false."
    }
    precondition {
      condition     = var.managed_encryption.create_service_account || var.managed_encryption.service_account_email != null
      error_message = "managed_encryption.service_account_email is required when create_service_account = false."
    }
  }
}

# One key per encrypted volume, keyed by the stable volume key.
resource "stackit_kms_key" "this" {
  for_each = local.encrypted_volumes

  project_id   = var.project_id
  region       = var.region
  keyring_id   = local.keyring_id
  display_name = "${var.managed_encryption.key_name_prefix}${each.key}"
  description  = var.managed_encryption.key_description
  algorithm    = var.managed_encryption.key_algorithm
  purpose      = var.managed_encryption.key_purpose
  protection   = var.managed_encryption.key_protection

  # Run the cross-variable checks first so a missing keyring_id is reported by them.
  depends_on = [terraform_data.encryption_checks]
}

resource "stackit_volume" "this" {
  for_each = var.volumes

  project_id        = var.project_id
  region            = var.region
  availability_zone = each.value.availability_zone
  name              = each.value.name
  size              = each.value.size
  performance_class = each.value.performance_class
  description       = each.value.description
  labels            = merge(var.labels, each.value.labels)

  # source is a nested single attribute → assign with = { ... } (never dynamic {})
  source = each.value.source

  # encryption_parameters is a nested single attribute → = { ... }
  encryption_parameters = local.encryption_parameters[each.key]
}

# Optional: attach a created volume to an existing server. Keyed by the SAME stable
# key as the volume (known at plan time), so for_each never runs over a
# known-after-apply value such as the created volume_id.
resource "stackit_server_volume_attach" "this" {
  for_each = {
    for k, v in var.volumes : k => v.attach_to_server_id
    if v.attach_to_server_id != null
  }

  project_id = var.project_id
  region     = var.region
  server_id  = each.value
  volume_id  = stackit_volume.this[each.key].volume_id
}
