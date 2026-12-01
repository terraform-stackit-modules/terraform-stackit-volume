output "volume_ids" {
  description = "Map of volume key to created volume ID."
  value       = { for k, v in stackit_volume.this : k => v.volume_id }
}

output "volume_names" {
  description = "Map of volume key to volume name."
  value       = { for k, v in stackit_volume.this : k => v.name }
}

output "volumes_encrypted" {
  description = "Map of volume key to whether the volume is encrypted."
  value       = { for k, v in stackit_volume.this : k => v.encrypted }
}

output "attached_server_ids" {
  description = "Map of volume key to the server ID it is attached to (only volumes with attach_to_server_id)."
  value       = { for k, a in stackit_server_volume_attach.this : k => a.server_id }
}

output "kms_keyring_id" {
  description = "ID of the keyring used for module-managed encryption (created or provided). Null when no volume sets encrypt = true."
  value       = local.any_encrypt ? local.keyring_id : null
}

output "kms_key_ids" {
  description = "Map of volume key to the ID of the KMS key created by the module (only volumes with encrypt = true)."
  value       = { for k, key in stackit_kms_key.this : k => key.key_id }
}

output "encryption_service_account_email" {
  description = "Email of the service account linked to the module-managed keys (created or provided). Null when no volume sets encrypt = true."
  value       = local.any_encrypt ? local.service_account_email : null
}
