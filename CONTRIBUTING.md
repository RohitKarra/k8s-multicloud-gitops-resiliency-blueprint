# Contributing to `k8s-multicloud-gitops-resiliency-blueprint`

Thank you for considering contributing to **k8s-multicloud-gitops-resiliency-blueprint**! Bug reports, documentation improvements, new checks/policies, test coverage, and architectural enhancements are all welcome.

By participating in this project, you agree to abide by our [Code of Conduct](CODE_OF_CONDUCT.md).

## Ways to Contribute

- **Good First Issues:** Check issues labelled [`good first issue`](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/issues?q=is%3Aopen+is%3Aissue+label%3A%22good+first+issue%22) or [`help wanted`](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/issues?q=is%3Aopen+is%3Aissue+label%3A%22help+wanted%22).
- **Bug Reports:** Open a [Bug Report](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/issues/new?template=bug_report.yml) with reproducible steps.
- **Feature Proposals:** Open a [Feature Request](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/issues/new?template=feature_request.yml) before starting large architectural changes.
- **Pull Requests:** Fork the repository, create a feature branch, and submit a PR against `main`.

## Local Development Setup

```bash
git clone https://github.com/<your-username>/k8s-multicloud-gitops-resiliency-blueprint.git
cd k8s-multicloud-gitops-resiliency-blueprint
pip install pyyaml
# Optional local tooling for full validation:
# terraform (>= 1.9), opa (>= 1.4), kubectl, kind, docker
```

## Key Codebase Areas

- `terraform/` — reusable `vpc`, `eks`, and `gke` modules plus AWS/GCP root stacks
- `policy/` — OPA/Rego policies (`labels`, `pdb`, `networkpolicy`, `security`) and tests
- `clusters/` & `apps/` — Flux CD GitRepositories, Kustomizations, and per-cloud overlays
- `redis-geo/` — primary/replica StatefulSets, Docker Compose lab, and failover simulator
- `scripts/` — deterministic chaos failover verifier (`chaos-verify.py`, `failover-check.sh`)
- `tests/` — Python unit, Terraform structure, YAML manifest, and chaos tests

## Running Tests & Quality Checks

Before opening a pull request, run the full local validation suite:

```bash
python3 -m unittest discover -s tests -v
bash scripts/failover-check.sh --trials 20 --writes 1000
terraform fmt -check -recursive terraform/
opa test policy/ -v
```

## Pull Request Guidelines

1. **Branch naming:** Use descriptive names such as `feat/add-azure-provider`, `fix/opa-pdb-match`, or `docs/update-quickstart`.
2. **Conventional PR titles:** PR titles are automatically validated against [Conventional Commits](https://www.conventionalcommits.org/):
   - `feat:` — new feature, check, provider, or policy
   - `fix:` — bug fix
   - `docs:` — documentation or README updates
   - `test:` — new or improved tests
   - `ci:` — GitHub Actions or automation changes
   - `refactor:` / `chore:` — internal cleanup or maintenance
3. **Keep changes focused:** One logical change per PR with accompanying unit/integration tests.
4. **Never commit credentials or real account IDs:** All fixtures, examples, and Terraform variables must use generic placeholder values. Secret scanning (`Gitleaks`) and IaC scanning (`Trivy`) run automatically on every PR.
5. **All CI checks must pass:** Unit/integration tests, CodeQL, Trivy, Gitleaks, and PR title validation run automatically.

## Questions?

Open a GitHub issue or reach out to `@RohitKarra`.
