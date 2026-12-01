terraform {
  required_version = ">= 1.4"

  required_providers {
    stackit = {
      source  = "stackitcloud/stackit"
      version = ">= 0.113.0"
    }
  }
}
