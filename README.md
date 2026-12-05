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

## Roadmap — designed, not yet live
- CI/CD via GitHub Actions with OIDC federation (keyless AWS auth)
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