output "volume_ids" {
  description = "The IDs of the volumes created by the example."
  value       = module.volumes.volume_ids
}

output "volumes_encrypted" {
  description = "Whether the volumes created by the example are encrypted."
  value       = module.volumes.volumes_encrypted
}

output "kms_key_ids" {
  description = "The IDs of the KMS keys created by the module (one per encrypted volume)."
  value       = module.volumes.kms_key_ids
}
