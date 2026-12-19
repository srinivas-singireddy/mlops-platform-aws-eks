# MLOps Platform on AWS EKS

A production-grade reference architecture for running ML workloads on
AWS EKS. Built as a portfolio project to demonstrate modern platform
engineering patterns: infrastructure as code, GitOps delivery,
observability, and cost-aware operations.

> **Status:** 🚧 Under active construction. Measured rebuild results below; roadmap at the end.

## Architecture at a glance
_Diagram forthcoming — [docs/architecture.md](docs/architecture.md)_

## Key design decisions
See [docs/adr/](docs/adr/) — each decision is documented with context,
alternatives, and trade-offs.

## What this demonstrates — built
- Terraform-provisioned AWS infrastructure (VPC, EKS, IAM, S3), four roots split by lifecycle
- GitOps delivery via ArgoCD (app-of-apps pattern)
- Observability stack: Prometheus, Grafana, Loki, Tempo (traces stored in S3 via IRSA), Alertmanager (Grafana Alloy as collector)
- Cost-aware operations: ephemeral cluster pattern, budget guardrails
- Karpenter Spot autoscaling — deployed and validated in a dev/ephemeral EKS environment
  (provision→consolidate cycle, IRSA auto-discovery confirmed)
- CI/CD with GitHub Actions and keyless AWS access (OIDC): PR checks in both repos,
  approval-gated rebuild, nightly safety-net destroy, branch protection with required checks

## Reproducible rebuild (measured)

The whole platform (network → EKS → ArgoCD → 7 GitOps apps) is created and
destroyed daily. `task rebuild-timed` runs one full cycle and appends a row
to [`docs/rebuild-log.csv`](docs/rebuild-log.csv):

- **apply** — Terraform network, cluster and platform roots
- **converge** — all ArgoCD apps Synced + Healthy on 2 consecutive polls
- **teardown** — ordered k8s pre-clean, then the three Terraform destroys
- **verify-clean** — account-wide check; fails on any leftover EKS, VPC,
  NAT, EC2, ENI, EIP, EBS or load balancer, and treats a failed query as a failure

Results, 3 consecutive hands-off runs (2026-12-05, main@8127f8f):

| | Median |
|---|---|
| Bring-up to all apps green | 19.7 min |
| Teardown to verified-empty account | 13.6 min |
| Full cycle | 33.5 min (range 33.2–34.3) |
| Leftover resources / finalizer fallbacks | 0 / 0 |

`HOLD=1` pauses before teardown for manual validation (excluded from the
hands-off count); `DRY_RUN=1` exercises the script without AWS changes.

## CI/CD: GitHub Actions with OIDC (keyless)

No AWS keys are stored in GitHub. Each workflow exchanges a short-lived GitHub
OIDC token for an IAM role. Each role trusts **one workflow file** only: the
repository's OIDC subject claim is customised to include `job_workflow_ref`,
so the trust policy pins repo + context + workflow file.

| Workflow | Trigger | Role (permissions) | Gate |
|---|---|---|---|
| `terraform-pr.yml` | every PR | `gha-mlops-plan` (ReadOnlyAccess) | — |
| `rebuild.yml` | manual only | `gha-mlops-apply` (AdministratorAccess) | environment `production`: manual approval, `main` only |
| `destroy.yml` | nightly + manual | `gha-mlops-destroy` (AdministratorAccess) | environment `teardown`: `main` only, no approval |

**PR checks (required by branch protection, both repos):**
- IaC repo: `terraform fmt`, `validate` and `tflint` on all four roots; a real
  read-only `plan` for network, posted as a PR comment.
- Deploy repo ([mlops-platform-deploy](https://github.com/srinivas-singireddy/mlops-platform-deploy)):
  every ArgoCD Application is rendered with `helm template` exactly as ArgoCD
  would, then validated with `kubeconform -strict` (Kubernetes 1.35 + CRD catalog;
  166 resources). A deliberately invalid `kind` fails the check and blocks the merge.

**Measured (2026-12-16):** CI bring-up 22 min (apply 1301 s + converge 24 s),
CI teardown 16 min, 0 leftovers. CI apply is ~18% slower than local, most
likely because each fresh runner downloads Terraform providers again.

**Design decisions**
- Plans on PRs for network only. cluster/platform cannot be planned before the
  root below them exists, and platform's Helm releases need cluster read access
  (Kubernetes Secrets). Their plans appear in the `rebuild.yml` log, right
  before each root is applied. Approval is therefore given per run, not per plan.
- Apply never runs on merge. Teardown is a separate workflow.
- Cluster access via explicit EKS access entries (local admin, apply role,
  destroy role), not "creator is admin", so whoever runs apply cannot
  silently lock others out.
- **Night-window guard:** GitHub scheduled runs are best-effort. Observed
  delays: one run ~12 h late (it destroyed a platform in daytime use), then
  3–4 h late over three nights. Scheduled destroys now act only between
  21:00 and 06:00 UTC, with a backup schedule. Arriving outside the window
  with resources running, a run destroys nothing and fails, so it alerts.

**Known gaps**
- Apply and destroy roles use AdministratorAccess (gated by trust policy and
  approval); a least-privilege policy is future work.
- Bootstrap state (OIDC provider, roles, state bucket) is local to one machine.
- A scheduled run that never arrives is silent; GitHub also disables schedules
  in public repos after ~60 days without activity. An independent alarm
  (budget alert or heartbeat) is on the backlog.
- tflint uses the bundled Terraform ruleset only (no AWS ruleset yet).

## Roadmap — designed, not yet live
- Model serving: KServe + vLLM for LLM inference on GPU node pools
- munich-rag-compliance running as a tenant workload on this platform

## Cost
See [docs/COST.md](docs/COST.md) — typical monthly spend during active
development: €20–30 with disciplined destroy/apply cycles.

## Running it yourself
_Instructions forthcoming as each phase completes._

## Author
Srinivas Singireddy — Cloud & DevOps / Platform Engineer, Munich
- LinkedIn: [linkedin.com/in/srinivas-singireddy](https://www.linkedin.com/in/srinivas-singireddy/)
- GitHub: [srinivas-singireddy](https://github.com/srinivas-singireddy)

## Documentation

- [Architecture overview](docs/architecture.md) — high-level system design with diagrams
- [Lessons learned](docs/lessons-learned.md) — issues, decisions, and architectural takeaways documented throughout the build
- [Architecture Decision Records](docs/adr/) — the reasoning behind specific choices