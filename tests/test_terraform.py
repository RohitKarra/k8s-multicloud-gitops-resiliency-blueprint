"""Structural tests for the Terraform stacks: every module has the required
files, provider version constraints are present, and no credentials or real
account IDs are hardcoded anywhere in the Terraform tree.
"""

import re
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
TF_ROOT = REPO_ROOT / "terraform"

MODULES = ["vpc", "gke", "eks"]
ROOTS = ["aws", "gcp"]

FORBIDDEN_PATTERNS = [
    re.compile(r"AKIA[0-9A-Z]{16}"),  # AWS access key IDs
    re.compile(r"aws_account_id\s*=\s*\"\d{12}\""),  # real account IDs
    re.compile(r"password\s*=\s*\"[^\"]+\""),  # hardcoded passwords
    re.compile(r"-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----"),
]


class TestTerraformStructure(unittest.TestCase):
    def test_modules_have_required_files(self):
        for module in MODULES:
            for fname in ("main.tf", "variables.tf", "outputs.tf"):
                path = TF_ROOT / "modules" / module / fname
                self.assertTrue(path.is_file(), f"missing {path}")

    def test_root_modules_have_required_files(self):
        for root in ROOTS:
            for fname in ("main.tf", "variables.tf", "outputs.tf"):
                path = TF_ROOT / root / fname
                self.assertTrue(path.is_file(), f"missing {path}")
            self.assertTrue(
                (TF_ROOT / root / "terraform.tfvars.example").is_file(),
                f"missing {root}/terraform.tfvars.example",
            )

    def test_provider_version_constraints_present(self):
        for tf_file in TF_ROOT.rglob("*.tf"):
            text = tf_file.read_text(encoding="utf-8")
            if "required_providers" in text:
                self.assertIn("version", text, f"{tf_file} lacks a version constraint")

    def test_no_hardcoded_credentials_or_account_ids(self):
        for tf_file in TF_ROOT.rglob("*.tf"):
            text = tf_file.read_text(encoding="utf-8")
            for pattern in FORBIDDEN_PATTERNS:
                self.assertIsNone(
                    pattern.search(text),
                    f"{tf_file} matches forbidden pattern {pattern.pattern}",
                )
        for tfvars in TF_ROOT.rglob("*.tfvars.example"):
            text = tfvars.read_text(encoding="utf-8")
            for pattern in FORBIDDEN_PATTERNS:
                self.assertIsNone(
                    pattern.search(text),
                    f"{tfvars} matches forbidden pattern {pattern.pattern}",
                )

    def test_no_tfvars_files_committed(self):
        committed = [
            p for p in TF_ROOT.rglob("terraform.tfvars") if p.is_file()
        ]
        self.assertEqual(committed, [], "terraform.tfvars must never be committed")

    def test_modules_are_referenced_by_roots(self):
        aws_main = (TF_ROOT / "aws" / "main.tf").read_text(encoding="utf-8")
        self.assertIn('source = "../modules/vpc"', aws_main)
        self.assertIn('source = "../modules/eks"', aws_main)
        gcp_main = (TF_ROOT / "gcp" / "main.tf").read_text(encoding="utf-8")
        self.assertIn('source = "../modules/gke"', gcp_main)

    def test_eks_module_has_windows_node_group(self):
        eks_main = (TF_ROOT / "modules" / "eks" / "main.tf").read_text(encoding="utf-8")
        eks_vars = (TF_ROOT / "modules" / "eks" / "variables.tf").read_text(
            encoding="utf-8"
        )
        self.assertIn('aws_eks_node_group" "windows"', eks_main)
        # Default Windows AMI type lives in variables.tf.
        self.assertIn("WINDOWS_CORE_2022_x86_64", eks_vars)

    def test_gke_module_is_vpc_native(self):
        gke_main = (TF_ROOT / "modules" / "gke" / "main.tf").read_text(encoding="utf-8")
        self.assertIn("ip_allocation_policy", gke_main)
        self.assertIn("secondary_ip_range", gke_main)


if __name__ == "__main__":
    unittest.main()
