mock_provider "stackit" {}

variables {
  project_id = "00000000-0000-0000-0000-000000000000"
}

run "no_encryption_creates_no_kms_resources" {
  command = plan

  variables {
    volumes = {
      plain = { availability_zone = "eu01-1", size = 10 }
    }
  }

  assert {
    condition     = length(stackit_kms_key.this) == 0 && length(stackit_kms_keyring.this) == 0 && length(stackit_service_account.this) == 0 && length(stackit_authorization_project_role_assignment.this) == 0
    error_message = "No KMS, service account or role resources expected."
  }
}

run "one_key_per_encrypted_volume" {
  command = plan

  variables {
    volumes = {
      a     = { availability_zone = "eu01-1", size = 10, encrypt = true }
      b     = { availability_zone = "eu01-1", size = 10, encrypt = true }
      plain = { availability_zone = "eu01-1", size = 10 }
    }
  }

  assert {
    condition     = length(stackit_kms_key.this) == 2 && length(stackit_kms_keyring.this) == 1 && length(stackit_service_account.this) == 1
    error_message = "Expected two keys sharing one keyring and one service account."
  }
}

run "encrypt_and_byok_are_exclusive" {
  command = plan

  variables {
    volumes = {
      both = {
        availability_zone = "eu01-1"
        size              = 10
        encrypt           = true
        encryption_parameters = {
          kek_key_id      = "k"
          kek_key_version = 1
          kek_keyring_id  = "r"
          service_account = "sa@sa.stackit.cloud"
        }
      }
    }
  }

  expect_failures = [var.volumes]
}

run "existing_keyring_requires_id" {
  command = plan

  variables {
    volumes = {
      a = { availability_zone = "eu01-1", size = 10, encrypt = true }
    }
    managed_encryption = { create_keyring = false }
  }

  expect_failures = [terraform_data.encryption_checks]
}

run "existing_service_account_requires_email" {
  command = plan

  variables {
    volumes = {
      a = { availability_zone = "eu01-1", size = 10, encrypt = true }
    }
    managed_encryption = { create_service_account = false }
  }

  expect_failures = [terraform_data.encryption_checks]
}

run "existing_keyring_and_service_account_are_reused" {
  command = plan

  variables {
    volumes = {
      a = { availability_zone = "eu01-1", size = 10, encrypt = true }
    }
    managed_encryption = {
      create_keyring         = false
      keyring_id             = "11111111-1111-1111-1111-111111111111"
      create_service_account = false
      service_account_email  = "sa@sa.stackit.cloud"
    }
  }

  assert {
    condition     = length(stackit_kms_keyring.this) == 0 && length(stackit_service_account.this) == 0 && length(stackit_kms_key.this) == 1 && length(stackit_authorization_project_role_assignment.this) == 1
    error_message = "Existing keyring and service account must be reused; only key and role assignment are created."
  }
}

run "role_assignment_can_be_disabled" {
  command = plan

  variables {
    volumes = {
      a = { availability_zone = "eu01-1", size = 10, encrypt = true }
    }
    managed_encryption = { create_role_assignment = false }
  }

  assert {
    condition     = length(stackit_authorization_project_role_assignment.this) == 0 && length(stackit_kms_key.this) == 1
    error_message = "No role assignment expected when create_role_assignment = false."
  }
}

run "service_account_name_too_long" {
  command = plan

  variables {
    volumes = {
      a = { availability_zone = "eu01-1", size = 10, encrypt = true }
    }
    managed_encryption = { service_account_name = "this-name-is-way-longer-than-twenty" }
  }

  expect_failures = [var.managed_encryption]
}
