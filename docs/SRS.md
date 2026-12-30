# Software Requirements Specification (SRS)
## Automated Hybrid Cloud Disaster Recovery Orchestrator

| Attribute | Value |
|---|---|
| **Project Name** | Automated Hybrid Cloud Disaster Recovery Orchestrator (`hybrid-dr-orchestrator`) |
| **Document ID** | `SRS-HYBRID-DR-001` |
| **Version** | `1.0` |
| **Date** | `2026-11-27` |
| **Author** | Saharsh Kumar (SAP ID: `500119028`, `Saharsh.119028@stu.upes.ac.in`) |
| **Institution** | UPES Dehradun |
| **Standard Alignment** | ISO/IEC/IEEE 29148 / IEEE 830 |

---

## 1. Introduction

### 1.1 Purpose
This Software Requirements Specification (SRS) defines the functional, non-functional, interface, security, and operational requirements for the **Automated Hybrid Cloud Disaster Recovery Orchestrator**. It establishes a verifiable specification grounded in the implemented architecture, Infrastructure as Code (IaC) modules, Python orchestrator service, and benchmarked chaos drills.

### 1.2 Scope
The system automates end-to-end disaster recovery (DR) for a 3-tier web workload running in a simulated on-premises private cloud, failing over to Amazon Web Services (AWS) in `ap-southeast-2` (Sydney) with zero human intervention, and failing back once primary health is restored.

In scope:
- Simulated on-premises 3-tier workload (Nginx reverse proxy, FastAPI application, PostgreSQL 16 database) and RPO sequence probe.
- Encrypted database base backups and continuous Write-Ahead Log (WAL) shipping to Amazon S3.
- Out-of-band Python orchestrator featuring a multi-signal quorum engine, deterministic Finite State Machine (FSM), atomic state persistence, leader locking, and JSONL audit logging.
- Split Terraform roots separating persistent foundation resources from ephemeral DR compute replicas.
- Automated Ansible configuration, database restoration, smoke testing, and reverse-sync failback.
- Real-time Mission Control web dashboard, CLI, AWS Step Functions ASL simulator, local Prometheus/Grafana observability, and FinOps cost-guard tooling.

### 1.3 Definitions, Acronyms, and Abbreviations
| Term | Definition |
|---|---|
| **ADR** | Architecture Decision Record; documented architectural trade-off in `docs/decisions/`. |
| **ASL** | Amazon States Language; JSON specification used by AWS Step Functions. |
| **CDC** | Change Data Capture; PostgreSQL logical decoding publication/slot mechanism (`dr_cdc_publication`, `dr_cdc_slot`). |
| **DR** | Disaster Recovery. |
| **FSM** | Finite State Machine governing deterministic failover transitions. |
| **IaC** | Infrastructure as Code (Terraform and Ansible). |
| **IMDSv2** | EC2 Instance Metadata Service Version 2 requiring session-oriented `http_tokens = "required"`. |
| **NAT** | Network Address Translation; residential/private gateway without static public IP exposure. |
| **PBKDF2** | Password-Based Key Derivation Function 2 (200,000 iterations with AES-256-CBC for backup encryption). |
| **Pilot Light** | DR strategy where data/backups and minimal core state live in AWS continuously, while compute is provisioned on demand during failover. |
| **RPO** | Recovery Point Objective; maximum tolerable data loss measured in seconds (`clock_timestamp() - max(written_at_utc)`). |
| **RTO** | Recovery Time Objective; maximum tolerable downtime from failure detection to verified recovery. |
| **Split-Brain** | Failure mode where both primary and DR sites accept concurrent writes, causing data divergence. |
| **SSM** | AWS Systems Manager Parameter Store, used for `/hybrid-dr/active-site` fencing and `/hybrid-dr/heartbeat/onprem`. |
| **TTL** | Time To Live; DNS record caching duration (capped at 60 seconds in Route 53). |
| **WAL** | PostgreSQL Write-Ahead Log segments archived continuously to S3. |

### 1.4 References
- [Project Specification](file:///Users/ajay/Downloads/hybrid-dr-orchestrator/docs/project-spec.md)
- [RTO & RPO Multi-Scenario Benchmark Report](file:///Users/ajay/Downloads/hybrid-dr-orchestrator/docs/rto-rpo-report.md)
- [Security Review & Threat Model](file:///Users/ajay/Downloads/hybrid-dr-orchestrator/docs/security.md)
- [Progress & Spend Ledger](file:///Users/ajay/Downloads/hybrid-dr-orchestrator/docs/PROGRESS.md)
- Architecture Decision Records: [ADR-001](file:///Users/ajay/Downloads/hybrid-dr-orchestrator/docs/decisions/ADR-001-onprem-platform.md), [ADR-002](file:///Users/ajay/Downloads/hybrid-dr-orchestrator/docs/decisions/ADR-002-orchestrator-placement.md), [ADR-003](file:///Users/ajay/Downloads/hybrid-dr-orchestrator/docs/decisions/ADR-003-dr-tier.md), [ADR-004](file:///Users/ajay/Downloads/hybrid-dr-orchestrator/docs/decisions/ADR-004-dns-and-healthchecks.md)

### 1.5 Overview
Section 2 describes the system context, user roles, operating environment, and architectural constraints. Section 3 specifies numbered functional requirements (`FR-01` through `FR-26`). Section 4 defines external interfaces. Section 5 details non-functional requirements (`NFR-01` through `NFR-15`). Section 6 provides a Requirements Traceability Matrix.

---

## 2. Overall Description

### 2.1 Product Perspective
The system is a self-contained hybrid-cloud DR control plane and simulated workload environment. Because the primary site sits behind home/lab NAT without a public static IP (per ADR-004), external Route 53 endpoint health checks cannot probe it directly. Instead, the orchestrator evaluates multi-class health signals (HTTP, TCP, and push heartbeat via SSM) and drives AWS APIs directly during failover.

```mermaid
flowchart LR
    subgraph OnPrem["Simulated On-Premises Site (Docker Compose)"]
        Nginx["Nginx Reverse Proxy"]
        App["FastAPI Workload (:8080)"]
        DB["PostgreSQL 16 + rpo_probe"]
        Shipper["Encrypted WAL & Base Backup Shipper"]
        Nginx --> App --> DB
        DB --> Shipper
    end

    subgraph ControlPlane["Out-of-Band Orchestrator"]
        Quorum["QuorumEngine"]
        FSM["FailoverStateMachine"]
        Dash["Mission Control Dashboard (:8500)"]
        Quorum --> FSM
    end

    subgraph AWS["AWS ap-southeast-2 (Pilot Light + Ephemeral DR)"]
        S3["S3 Backup Bucket (AES-256)"]
        SSM["SSM Parameter Store (/hybrid-dr/*)"]
        R53["Route 53 Private Zone (dr-lab.internal)"]
        EC2["Ephemeral EC2 Replica (t3.small)"]
    end

    Shipper -->|"TLS 1.3 + PBKDF2 AES-256"| S3
    ControlPlane -->|"HTTP / TCP Probes"| App
    ControlPlane -->|"Heartbeat & Fencing"| SSM
    ControlPlane -->|"Terraform & Ansible"| EC2
    ControlPlane -->|"API Cutover (TTL 60s)"| R53
    EC2 -->|"Restore & WAL Replay"| S3
```

### 2.2 Product Functions
1. **3-Tier Workload & RPO Instrumentation:** Serve CRUD traffic and write 1-second monotonic probe timestamps to measure exact data loss.
2. **Quorum-Based Failure Detection:** Confirm outages across independent fault domains while suppressing single-signal flaps and maintenance windows.
3. **Deterministic Failover Orchestration:** Execute fencing, provisioning, restoration, validation, and DNS cutover via a crash-resumable FSM.
4. **Split-Brain Fencing:** Prevent dual-master writes using an authoritative SSM parameter and fail-safe PostgreSQL read-only enforcement.
5. **Automated Failback & Teardown:** Reverse-sync delta data from AWS to on-premises and destroy ephemeral AWS compute to stop billing.
6. **Observability & Mission Control:** Provide a live web UI, CLI, JSONL audit trail, and Prometheus/Grafana monitoring.
7. **FinOps & Security Guardrails:** Enforce account allow-lists, least-privilege IAM, encrypted backups, and zero-cost teardown verification.

### 2.3 User Classes and Characteristics
| User Class | Description | Primary Interfaces |
|---|---|---|
| **SRE / System Operator** | Configures thresholds, monitors health, toggles maintenance mode, and reviews audit logs. | CLI (`hybrid-dr`), Mission Control Web Dashboard (`:8500`), Grafana |
| **DR / Chaos Auditor** | Executes controlled outage drills, evaluates RTO/RPO reports, and audits FinOps spend. | `scripts/drill.sh`, `scripts/chaos_*.sh`, `scripts/cost_guard.sh` |
| **CI/CD Automation** | Runs static analysis, security scans, unit/property tests, and read-only Terraform plans. | GitHub Actions workflows, `Makefile` |

### 2.4 Operating Environment
- **Host OS:** macOS (Apple Silicon / Intel) or Linux workstation (16 GB RAM target per `docs/project-spec.md`).
- **Container Runtime:** Docker Engine & Docker Compose (`infra/onprem/docker-compose.yml`, `infra/monitoring/docker-compose.yml`).
- **Orchestrator Runtime:** Python 3.11+ (`orchestrator/pyproject.toml`), FastAPI, Uvicorn, Pydantic, Boto3, PyYAML.
- **IaC Tooling:** Terraform `>= 1.7.0` (`hashicorp/aws ~> 5.40`, S3 native locking `use_lockfile = true`), Ansible.
- **Target Cloud Region:** AWS `ap-southeast-2` (Sydney) under profile `dr-sandbox` and account guard `DR_ALLOWED_ACCOUNT_ID`.

### 2.5 Design and Implementation Constraints
1. **Lite-Mode Primary Site (ADR-001):** Docker Compose is the primary local runner due to RAM constraints, while maintaining Ansible compatibility for VM targets.
2. **Failure-Domain Isolation (ADR-002):** The orchestrator must not depend on the on-premises site it monitors (dual-mode: AWS Witness `t4g.nano` in production or external host runner for demos).
3. **Pilot Light Tier (ADR-003):** Compute must not run continuously in AWS; standing monthly cost must stay near zero (`<= $15/mo` budget ceiling).
4. **Behind-NAT Health Checking (ADR-004):** Route 53 cannot probe RFC 1918 local addresses directly; cutover is driven by the orchestrator API after quorum confirmation.
5. **Separated Terraform Roots:** Persistent state/foundation (`infra/aws/persistent/`) and ephemeral DR compute (`infra/aws/envs/dr/`) must remain strictly isolated so teardown never destroys persistent data.
6. **Dry-Run Default:** `OrchestratorConfig.dry_run` defaults to `True`; live AWS provisioning via CLI requires `--i-understand-this-provisions-aws`.

### 2.6 Assumptions and Dependencies
- Operator workstation has valid AWS CLI credentials for profile `dr-sandbox` and `DR_ALLOWED_ACCOUNT_ID` configured when running live cloud drills.
- Docker daemon is running for local on-premises simulation and monitoring stacks.
- SSH keypair (`~/.ssh/id_rsa` / `.pub`) is available for Ansible provisioning of ephemeral EC2 instances.

---

## 3. System Features and Functional Requirements

### 3.1 Sample 3-Tier Workload & RPO Telemetry
- **FR-01:** The system shall deploy a 3-tier simulated on-premises stack consisting of Nginx, a FastAPI service (`app/main.py`), and PostgreSQL 16 (`infra/onprem/docker-compose.yml`).
- **FR-02:** The FastAPI application shall expose:
  - `GET /healthz`: Verifies end-to-end PostgreSQL connectivity, returning HTTP `200` (`status: "ok"` or `"degraded_fenced"` when read-only) or HTTP `503` when database connectivity fails.
  - `POST /items` and `GET /items`: Create and list persistent `Item` records (`name` max length 128, optional `description`).
  - `GET /probe/latest`: Return the newest `RPOProbe` record (`probe_id`, `written_at_utc`, `cluster_node`).
- **FR-03:** A continuous RPO probe writer (`app/rpo_probe.py`) shall insert a monotonic sequence entry and UTC timestamp into `rpo_probe` at 1-second intervals so post-recovery RPO can be measured empirically.

### 3.2 Multi-Signal Quorum Health Monitoring
- **FR-04:** `QuorumEngine` (`orchestrator/src/hybrid_dr/quorum.py`) shall evaluate independent `SignalProvider` probes categorized by `SignalClass` (`http`, `tcp`, `heartbeat`, `external`).
- **FR-05:** Failover shall be triggered **only** when all of the following conditions hold:
  1. `maintenance_mode` is `False` (otherwise `consecutive_failures` resets to `0` and failover is suppressed).
  2. Flapping cooldown (`cooldown_seconds = 60` default) has elapsed since `last_failover_decision_ts`.
  3. At least `2` independent `SignalClass` fault domains report `SignalStatus.FAILED` simultaneously.
  4. If `SignalClass.EXTERNAL` providers are configured, at least one external provider agrees (`FAILED`).
  5. Consecutive qualifying failures reach `quorum_failure_threshold` (`3` default).
- **FR-06:** Any single-class failure or transient healthy check shall reset `consecutive_failures` to `0` to prevent false positives.
- **FR-07:** `QuorumEngine.get_summary()` shall expose current failure count, threshold, maintenance flag, and per-signal latency/status diagnostics.

### 3.3 Deterministic Failover Finite State Machine
- **FR-08:** `FailoverStateMachine` (`orchestrator/src/hybrid_dr/state_machine.py`) shall enforce strict transitions across `FailoverState` values:
  - `IDLE -> FENCING`
  - `FENCING -> PROVISIONING | FAILED_NEEDS_HUMAN`
  - `PROVISIONING -> RESTORING | FAILED_NEEDS_HUMAN`
  - `RESTORING -> TESTING | FAILED_NEEDS_HUMAN`
  - `TESTING -> CUTOVER | FAILED_NEEDS_HUMAN`
  - `CUTOVER -> COMPLETED | FAILED_NEEDS_HUMAN`
  - `COMPLETED -> IDLE` (post-failback reset)
  - `FAILED_NEEDS_HUMAN -> IDLE` (post-remediation reset)
- **FR-09:** Attempting any transition outside `LEGAL_TRANSITIONS` shall raise `InvalidTransitionError`.

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> FENCING: "Quorum Confirmed"
    FENCING --> PROVISIONING: "SSM Fenced"
    PROVISIONING --> RESTORING: "Terraform Ready"
    RESTORING --> TESTING: "DB Restored & Promoted"
    TESTING --> CUTOVER: "Smoke Tests Pass"
    CUTOVER --> COMPLETED: "Route 53 Updated"
    COMPLETED --> IDLE: "Failback Complete"

    FENCING --> FAILED_NEEDS_HUMAN: "Action Error"
    PROVISIONING --> FAILED_NEEDS_HUMAN: "Action Error"
    RESTORING --> FAILED_NEEDS_HUMAN: "Action Error"
    TESTING --> FAILED_NEEDS_HUMAN: "Action Error"
    CUTOVER --> FAILED_NEEDS_HUMAN: "Action Error"
    FAILED_NEEDS_HUMAN --> IDLE: "Manual Reset"
```

- **FR-10:** `FileStateStorage` shall persist the current state atomically using a temporary file, `os.fsync()`, and `os.replace()` (`state_file = "/tmp/hybrid_dr_state.json"` default) so process crashes resume from the last completed stage without duplicating prior actions (verified in `DRILL-03`).
- **FR-11:** `FileLeaderLock` shall acquire a non-blocking exclusive `fcntl.flock` (`lock_file = "/tmp/hybrid_dr.lock"`) before running `advance_to_completion()` to prevent concurrent orchestrator execution.

### 3.4 Split-Brain Protection & Fencing
- **FR-12:** Before provisioning or DNS cutover, the `FENCING` stage shall set the AWS SSM Parameter `/hybrid-dr/active-site` to `aws`.
- **FR-13:** The on-premises database tier shall treat `/hybrid-dr/active-site != "onprem"` (or unreachable SSM parameter beyond the timeout window) as a fencing signal to enforce `default_transaction_read_only = on` (reported by `/healthz` as `degraded_fenced`).

### 3.5 Ephemeral Cloud Provisioning & Configuration
- **FR-14:** Persistent AWS infrastructure (`infra/aws/persistent/main.tf`) shall manage S3 backup/state storage, Route 53 private hosted zone (`dr-lab.internal`), IAM roles (`dr-orchestrator-role`, `dr-onprem-backup-writer`, `dr-github-actions-readonly`), SSM parameter `/hybrid-dr/active-site`, and AWS Budget alerts.
- **FR-15:** Ephemeral DR infrastructure (`infra/aws/envs/dr/main.tf`) shall provision the VPC, security group (SSH restricted to operator `/32` IP), Elastic IP, and EC2 `t3.small` instance on demand, generating the Ansible inventory from Terraform outputs.
- **FR-16:** Ansible playbooks (`ansible/playbooks/`) shall configure the DR host (`site.yml`), restore PostgreSQL (`restore_db.yml`), validate endpoints (`smoke_tests.yml`), and execute reverse-sync failback (`failback.yml`). Additional modular IaC blueprints (`infra/aws/modules/cloudfront`, `elastic_beanstalk`, `sns`, `infra/config-management`) support extended cloud-native deployment patterns.

### 3.6 Backup, Encryption & Database Recovery
- **FR-17:** `infra/onprem/db/backup_base.sh` and `archive_wal.sh` shall compress and client-side encrypt PostgreSQL base backups and WAL segments using PBKDF2 AES-256-CBC (200,000 iterations) before uploading to S3.
- **FR-18:** During `RESTORING`, the DR host shall fetch the latest encrypted base backup and WAL segments from S3, decrypt them (`restore_wal.sh`), replay WALs, and promote PostgreSQL (`pg_is_in_recovery() = false`).
- **FR-19:** During failback (`make failback` / `failback.yml`), delta data from the AWS replica shall be exported, restored to the primary PostgreSQL instance, verified for `items` and `rpo_probe` continuity, and followed by SSM reset (`onprem`) and `terraform destroy` of `infra/aws/envs/dr/`.

### 3.7 DNS Cutover & Notifications
- **FR-20:** Upon passing `TESTING`, the `CUTOVER` stage shall upsert the Route 53 `A` record `app.dr-lab.internal` with a `60`-second TTL pointing to the AWS replica Elastic IP.
- **FR-21:** `WebhookNotifier` (`notifier.py`) and `actions/notification.py` (SNS integration) shall dispatch alerts on critical transitions such as `FAILED_NEEDS_HUMAN` (`FAILOVER_STALLED`).

### 3.8 Mission Control Web Dashboard & CLI
- **FR-22:** The CLI (`orchestrator/src/hybrid_dr/cli.py`) shall support subcommands: `status`, `drill`, `run`, `failback`, and `dashboard` (default `--host 0.0.0.0 --port 8500`).
- **FR-23:** The FastAPI dashboard (`orchestrator/src/hybrid_dr/dashboard.py`) shall serve the single-page Mission Control UI at `GET /` and expose REST endpoints:
  - `GET /api/status`: Current FSM state, dry-run flag, fencing site, live signal probe results, quorum counters, benchmark metrics, cost summary, CDC status, and DNS routing info.
  - `GET /api/audit`: Latest 50 JSONL audit entries merged from `config.audit_log_file`, `audit/drills.jsonl`, and `audit/chaos.jsonl`.
  - `POST /api/drill`: Trigger background failover drill (`dry_run` boolean).
  - `POST /api/failback`: Tear down ephemeral Terraform resources and reset state to `IDLE`.
  - `POST /api/maintenance`: Toggle `maintenance_mode`.
  - `POST /api/chaos`: Trigger simulated or live (`docker compose stop/start`) blackout/recovery.
- **FR-24:** Chaos scripts (`scripts/chaos_kill_onprem.sh`, `scripts/chaos_network_drop.sh`) shall require `--confirm`, support `--dry-run`, and restrict targets strictly to hosts listed in `lab-inventory.yml`.

### 3.9 Cloud-Native Step Functions & Observability
- **FR-25:** `StepFunctionsSimulator` (`orchestrator/src/hybrid_dr/step_functions.py`) shall validate Amazon States Language (ASL) JSON structure (`StartAt`, `States`, `Next`, `Catch`) and simulate execution paths offline (`infra/aws/modules/step-functions/asl/hybrid_dr_state_machine.json`).
- **FR-26:** Every FSM transition shall be recorded in append-only JSONL audit logs with UTC timestamps (`JsonlAuditLogger`), alongside local Prometheus, Alertmanager, and Grafana observability (`infra/monitoring/docker-compose.yml`).

---

## 4. External Interface Requirements

### 4.1 User Interfaces
- **CLI (`hybrid-dr-orchestrator`):** Terminal interface reporting live signal status, FSM progress, and drill results.
- **Mission Control Web UI (`http://localhost:8500`):** Browser-based SPA displaying live quorum signals, FSM pipeline stages, RPO/RTO KPIs, DNS/CDC status, and interactive drill/chaos/failback controls.

### 4.2 Hardware Interfaces
- Runs on standard x86_64 or ARM64 workstation hardware (minimum 16 GB RAM recommended for full Docker + monitoring stacks). No specialized hardware appliances are required.

### 4.3 Software & API Interfaces
- **Workload API:** FastAPI over HTTP/JSON on port `8080` (`/healthz`, `/items`, `/probe/latest`).
- **Dashboard API:** FastAPI over HTTP/JSON on port `8500` (`/api/status`, `/api/audit`, `/api/drill`, `/api/failback`, `/api/maintenance`, `/api/chaos`).
- **AWS Service APIs:** Boto3 / AWS CLI over HTTPS (TLS 1.3) for EC2, VPC, S3, Route 53, SSM Parameter Store, IAM, SNS, and AWS Budgets.

### 4.4 Communications Interfaces
- **Site-to-Site VPN:** WireGuard tunnel templates (`infra/networking/wg-onprem.conf.template`, `wg-aws.conf.template`) using Curve25519 / ChaCha20-Poly1305.
- **Remote Configuration:** SSH (TCP port `22`) restricted to the operator's `/32` public IP for Ansible execution.
- **Database Replication/Tunneling:** PostgreSQL TCP port `5432` (and SSH-tunneled port `54321` during failback).

---

## 5. Non-Functional Requirements

### 5.1 Performance & Recovery Objectives
- **NFR-01 (RPO Target):** Data loss during catastrophic failure shall not exceed `300` seconds (5 minutes). Measured across `DRILL-01`, `DRILL-02`, and `DRILL-03` at **290 seconds** (`docs/rto-rpo-report.md`).
- **NFR-02 (RTO Target):** Target SLA is `<= 900` seconds (15 minutes). Cold baseline on vanilla Ubuntu 24.04 AMI measured **1,272 seconds** (~21.2 min) in `DRILL-01` (`1,332s` with 60s DNS TTL lag in `DRILL-02`; `1,287s` with 15s supervisor restart in `DRILL-03`); Golden AMI architecture target is **< 420 seconds** (7 minutes, estimate per `docs/rto-rpo-report.md`).
- **NFR-03 (Failback Duration):** Complete reverse-sync failback and ephemeral teardown completed in **80 seconds** (~1.3 min) with zero transaction loss (`docs/rto-rpo-report.md`).

### 5.2 Reliability & Fault Tolerance
- **NFR-04 (Crash Resumption):** The orchestrator shall survive mid-failover termination (`SIGKILL`) and resume monotonically from the persisted state without creating duplicate AWS resources (`DRILL-03`).
- **NFR-05 (Anti-Flapping):** `QuorumEngine` shall enforce a 60-second cooldown and 3-consecutive-check threshold across >= 2 signal classes to prevent oscillation.
- **NFR-06 (Idempotency):** Repeated Terraform and Ansible runs shall converge without destructive side effects.

### 5.3 Security Requirements
- **NFR-07 (Encryption at Rest & In Transit):** Backups shall be client-side encrypted (PBKDF2 AES-256-CBC, 200,000 iterations), stored with S3 SSE-S3 AES-256, and transferred over TLS 1.3 (`docs/security.md`).
- **NFR-08 (S3 Ransomware Protection):** S3 bucket versioning and all four Public Access Block settings shall remain enabled; `dr-onprem-backup-writer` shall carry an explicit IAM `Deny` on `s3:DeleteObject` and `s3:DeleteObjectVersion`.
- **NFR-09 (Least-Privilege IAM & OIDC):** `dr-orchestrator-role` is scoped to the specific hosted zone and SSM parameter; `dr-github-actions-readonly` uses OIDC with read-only permissions (`docs/security.md`).
- **NFR-10 (EC2 Metadata Hardening):** EC2 instances enforce IMDSv2 (`http_tokens = "required"`), with documented `WAIVER-001` (`http_put_response_hop_limit = 2`) and `WAIVER-002` (port 22 `/32` CIDR).
- **NFR-11 (Secret Hygiene):** Zero secrets may be committed to Git; `gitleaks` scans the repository prior to commits.

### 5.4 Cost & FinOps Requirements
- **NFR-12 (Account Guardrail):** All live AWS actions shall verify `aws sts get-caller-identity` matches `DR_ALLOWED_ACCOUNT_ID` (`758579869433`) using profile `dr-sandbox`.
- **NFR-13 (Budget & Cost Visibility):** Standing compute cost shall remain **$0.00/month** outside active drills; Pilot Light standing DNS cost is **$0.50/month**, and full purge (`make zero-cost`) shall achieve **$0.000/month** verified via `scripts/cost_guard.sh`.

### 5.5 Maintainability & Verification
- **NFR-14 (Static Typing & Linting):** Python code shall pass `mypy --strict` (0 errors across 34 files) and `ruff`; Terraform shall pass `terraform fmt -check -recursive` and `terraform validate`.
- **NFR-15 (Automated Test Coverage):** All FSM transitions, quorum invariants, Hypothesis property tests, dashboard APIs, and ASL simulations shall pass `pytest` (`46/46` tests passing).

---

## 6. Requirements Traceability Matrix (RTM)

| Requirement ID(s) | Component / File | Verification Method |
|---|---|---|
| `FR-01` – `FR-03` | `app/main.py`, `app/rpo_probe.py`, `infra/onprem/docker-compose.yml` | `make lab-up`, `make lab-test`, `DRILL-01` |
| `FR-04` – `FR-07` | `orchestrator/src/hybrid_dr/quorum.py`, `signals/` | `tests/test_quorum.py`, `tests/test_properties.py` |
| `FR-08` – `FR-11` | `orchestrator/src/hybrid_dr/state_machine.py`, `interfaces.py` | `tests/test_state_machine.py`, `DRILL-03` |
| `FR-12` – `FR-13` | `orchestrator/src/hybrid_dr/actions/fencing.py`, `app/database.py` | `DRILL-01`, `docs/security.md` |
| `FR-14` – `FR-16` | `infra/aws/persistent/main.tf`, `infra/aws/envs/dr/main.tf`, `ansible/playbooks/` | `tests/test_terraform_runner.py`, `DRILL-01`, `make failback` |
| `FR-17` – `FR-19` | `infra/onprem/db/backup_base.sh`, `archive_wal.sh`, `restore_wal.sh`, `failback.yml` | `make restore-test`, `DRILL-01`, `docs/rto-rpo-report.md` |
| `FR-20` – `FR-21` | `orchestrator/src/hybrid_dr/actions/dns.py`, `notifier.py`, `notification.py` | `DRILL-02`, `tests/test_actions.py` |
| `FR-22` – `FR-24` | `orchestrator/src/hybrid_dr/cli.py`, `dashboard.py`, `scripts/chaos_*.sh` | `tests/test_cli.py`, `tests/test_dashboard.py` |
| `FR-25` – `FR-26` | `orchestrator/src/hybrid_dr/step_functions.py`, `audit.py`, `infra/monitoring/` | `tests/test_step_functions.py`, `tests/test_audit.py` |
| `NFR-01` – `NFR-15` | `docs/rto-rpo-report.md`, `docs/security.md`, `scripts/cost_guard.sh` | `make orch-test`, `./scripts/cost_guard.sh`, `DRILL-01..03` |
