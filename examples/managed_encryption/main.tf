#####################################################################################
# "managed_encryption" example: requires only `project_id`.
#
# Two volumes set `encrypt = true`, so the module creates TWO KMS keys (one per
# volume) in a shared keyring, plus one service account holding kms.admin on the
# project. The third volume is not encrypted.
#
# Prerequisite: the caller needs the "IAM Member Admin" role on the project to
# create the role assignment (provider experiment "iam", see versions.tf).
#####################################################################################

module "volumes" {
  source = "../.."

  project_id = var.project_id

  volumes = {
    data_a = {
      availability_zone = "eu01-1"
      name              = "example-managed-a"
      size              = 10
      encrypt           = true
    }
    data_b = {
      availability_zone = "eu01-1"
      name              = "example-managed-b"
      size              = 10
      encrypt           = true
    }
    plain = {
      availability_zone = "eu01-1"
      name              = "example-plain"
      size              = 10
    }
  }

  managed_encryption = {
    keyring_name         = "example-managed-volumes"
    service_account_name = "managed-vol-sa" # max 20 characters
  }
}
