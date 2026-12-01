package test

import (
	"os"
	"testing"

	"github.com/gruntwork-io/terratest/modules/terraform"
)

func TestExamplesManagedEncryption(t *testing.T) {

	// Provisioning encrypted volumes is slow; CI runs only the "basic" example.
	// This example self-skips unless TERRATEST_RUN_ALL is set. Run it locally with:
	//   TERRATEST_RUN_ALL=1 go test -v -timeout 45m ./...
	if os.Getenv("TERRATEST_RUN_ALL") == "" {
		t.Skip("skipping long-running example in CI; set TERRATEST_RUN_ALL=1 to run")
	}

	terraformOptions := &terraform.Options{
		TerraformDir: "../examples/managed_encryption",
		Vars: map[string]interface{}{
			"project_id": os.Getenv("STACKIT_PROJECT_ID"),
		},
	}

	defer terraform.Destroy(t, terraformOptions)
	terraform.InitAndApply(t, terraformOptions)

	// One key per encrypted volume.
	keyIDs := terraform.OutputMap(t, terraformOptions, "kms_key_ids")
	if len(keyIDs) != 2 {
		t.Fatalf("expected 2 KMS keys, got %d", len(keyIDs))
	}
}
