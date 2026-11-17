# A web governance service — assessment

Date: 2026-11-17
Status: **assessment only** — nothing is agreed, nothing is built, no ADR follows from
this yet. Written from the engine as it stands at `274d292` and from the Hub platform
as it stands today.

Origin: Martin asked what it would take to build a web version of this engine on
Storage + Functions with the Hub portal's front end, and what features it needs.

## What Martin set (recorded, this session)

| Decision | Words |
|---|---|
| Data | Storage Account |
| API / MCP | Azure Functions |
| Front end | the same as the Hub portal |
| Commercial shape | a **free SaaS** that connects to **any** Azure DevOps organisation; **closed licence**; we run the governance system as a service |
| Enterprise shape | some customers will want **their own version installed** (on-prem / their own subscription), and that is **offered at a price** |

Everything below is my reading of what follows from those five lines.

## What exists today

The engine is PowerShell, ~4,400 lines of logic and ~2,100 lines of Pester, with no
state of its own: it reads authored YAML from a `-ProgramsRoot`, compiles a resolved
model, and reconciles a live organisation against it.

| Part | Lines | What it is |
|---|---|---|
| `Private/AzureDevOps/AzureDevOps.ps1` | 1,984 | ~90 helpers over ~30 REST families: projects, areas, iterations, teams, team settings, repos, graph groups and members, entitlements, build folders, query folders, tags, WIQL, and five security namespaces via `accesscontrolentries` / `accesscontrollists` |
| `Private/Compile/*` | 1,385 | import → validate → resolve (incl. iteration cadence) → write `resolved.yaml` |
| `Private/Compliance/Invoke-GovernanceReconcile.ps1` | 1,415 | one corrective reconciler driving plan, apply and audit over every resource type |
| `Private/Compliance/*` (rest) | 1,434 | pure evaluators, preflight data/findings, report rendering, templates |
| `Public/*` | ~1,000 | the nine verbs: build, validate, plan, apply, audit, preflight, preflight-report, connect, doctor |
| Auth | — | Entra-first (`az` session, per-program `AZURE_CONFIG_DIR` context, ADR-012), PAT as explicit opt-out or CI fallback |

Resource types governed: project, area paths, iteration cadence, teams (+ area config,
backlog visibility, iteration windows, team administrators), security groups and their
membership, repos (+ ACLs), pipeline folders (+ ACLs), shared query folders (+ ACLs),
area-path work-item access, sanctioned tags (via the anchor work item), and prune of
orphans. Plus preflight: a read-only two-org migration-readiness pass with per-team
rendered reports.

That is the asset. A web product does not need new compliance rules; it needs the
rules to run **somewhere else, for someone else, on a schedule, with a history**.

## What the Hub already gives you

This is the reason the answer is "months of work" rather than "a year". The Hub's
platform is not a front end — it is most of a product.

| Already there | What it means here |
|---|---|
| `NKDAgility.API.Host` — .NET 10 isolated Functions, v4, 20-min timeout, App Insights | the API host exists; a capability is three projects and a `ProjectReference` |
| Slice shape: `{Capability}.Core` (domain + ports) / `.Service` (functions, handlers, MCP tools) / `.Storage` (table store) | the shape a `Governance` capability must take, enforced by `NKDAgility.API.Architecture.Tests` |
| `Mcp.Service` + `ModelContextProtocol.AspNetCore` in the Host | MCP is a per-slice `{X}McpTools.cs` with read/write hints — not a separate server to build |
| `Auth.Service`, `Account.*`, `Permissions.*` (fixed catalog, grants, roles, history) | sign-in, sessions, and `Governance.Read` / `.ReadWrite` / `.PersonalData` style gating already have a home |
| `Jobs.Service` (queue + timer jobs), `Extensions` hooks, `Notifications`, `Mail` | scheduled audits, long applies and "tell me when drift appears" are existing mechanisms |
| `Health.Service`, `Telemetry`, capability health checks | `doctor` has a shape to fit into |
| Portal: Blazor WASM on Static Web Apps, `Portal.Shell` (nav, personas, failure notices, refusals, appearance), lazy-loaded feature slices, `Portal.BrowserTests` | the console is `NKDAgility.Portal.Governance` plus pages; the shell, auth and nav are not yours to build |
| `build-api.ps1` / `build-portal.ps1`, gates, GitVersion, merge queue | release machinery exists |
| `docs/systems/<name>.md` + surface/seam catalogs | where the system gets documented, and the integrity gate that keeps it honest |

So "front end same as Hub portal" is not only a visual decision — it commits the
service to the Hub's API conventions, its permission model, its job kernel and its
build. That is the right call, and it is the single biggest cost saving available.

## The three decisions that shape everything else

### 1. The engine's language

The Hub host is .NET 10 isolated. A PowerShell module cannot live inside it, and a
second Functions app with the PowerShell worker would be outside the auth middleware,
the permission catalog, the job kernel and the architecture tests — which is to say,
outside the product.

**Recommendation: port the compiler, the evaluators and the ADO client to C#** as
`NKDAgility.API.Governance.Core` / `.Service` / `.Storage`, and keep the PowerShell
module as the open-source CLI and the CI path. The YAML program format is the shared
contract between them, and `tests/fixtures/programs/odyssey/` becomes a **conformance
fixture both implementations must resolve identically** — same resolved model, same
findings, byte-for-byte. Without that fixture you will have two divergent rule engines
inside a year, and the ethos ("config is truth") dies quietly.

Cost: this is the big number. ~3,000 lines of C# for compile + evaluate + REST client,
plus ~1,500 of tests. The reconciler's *shape* ports cleanly (it is already
check-then-create-or-correct per resource type); the ACL/namespace code is the fiddly
part and is where live-org testing is unavoidable.

Rejected alternative: run the PowerShell engine as a container job and have Functions
orchestrate it. Faster to a demo, and it keeps one rule engine — but every run is a
process boundary with no typed result, the on-prem story gains a second runtime, and
the Hub's own patterns (ports, hooks, health, MCP hints) can't reach inside it. Worth
keeping in the back pocket for `preflight` only, which is report-shaped and long-running.

### 2. Where authored config lives

Today: YAML in the customer's own git repo, passed in by path. The repo *is* the
version history, the review gate and the attribution.

A free SaaS cannot assume a repo. Options:

| Mode | How it works | Cost |
|---|---|---|
| **Storage-native** | the program is a record in the service; every save mints an immutable version with who/when/why; the portal is the authoring surface | you must rebuild review, diff, approval and history that git gave you for nothing |
| **Git-backed** | the customer connects a repo; the service reads it, plans on webhook, never writes | no authoring UI needed, but the free tier needs a repo and a PR habit |
| **Both** | storage-native record, with import from and export to a repo, and a connected-repo mode where git wins | most work, widest audience |

**Recommendation: storage-native as the system of record, with git import/export from
day one and connected-repo mode as an enterprise mode later.** The rule that replaces
"the file in git is truth" must be written down before any code: *the stored program
version is truth; every version is immutable, attributable and diffable; a run always
records the exact version it ran.* That sentence is what keeps this a compliance
engine rather than a provisioning portal.

### 3. How the service reaches a customer's Azure DevOps

The crux, and the thing most likely to decide whether the free tier is viable.

- Azure DevOps enforces **its own permission model**, so whatever identity we use has
  to be added to the customer's organisation and granted real ADO permissions —
  Project Collection Administrator for the security-namespace writes `apply` makes.
  Today's `doctor` probe is exactly the right onboarding wizard for this.
- **Service principals** can be multi-tenant, but ADO needs a service principal
  *instance in the organisation's own tenant*, and **each SP counts as a licence in
  each organisation it is added to**. That is a real per-customer cost on a free tier.
- **Delegated Entra tokens** (the operator signs in, consents, we call ADO as them)
  carry the human's real permissions, store no secret, and attribute every change to a
  person — which is what an audit trail wants. They need a present user, or a stored
  refresh token, which is its own risk.
- **Azure DevOps' own OAuth app model is closing**: new registrations stopped in 2025
  and retirement is signalled for 2026 with no published date. Entra ID OAuth is the
  path; all ADO REST APIs accept Entra tokens. Note the edges: Entra apps do not yet
  cover Microsoft-account-only users for the ADO resource, and re-consent is expected
  rather than a silent backend swap. **Verify the current state before committing** —
  this was a web search, not a Microsoft commitment.

**Recommendation: delegated Entra token for anything interactive (validate, plan,
apply), per-tenant service principal for anything scheduled (audit, drift
notification), PAT in Key Vault as a reluctant third mode for organisations that
forbid both.** Build mode resolution as a first-class concept — the engine already has
`Resolve-AdoAuthMode`, so the idea survives the port.

## Features the product needs

"Where from" reads: **port** (exists in PowerShell, must be ported), **Hub** (the
platform already does it), **new** (does not exist anywhere yet).

### Connect and verify
| Feature | Where from |
|---|---|
| Connect an organisation: tenant, consent, identity mode, verify reach | new |
| Permission preflight — `doctor` as a wizard, naming each missing ADO permission and who must grant it | port + new UI |
| Re-verify on a schedule; tell the operator when a consent or PAT is about to lapse | Hub (jobs, mail) |

### Author and compile
| Feature | Where from |
|---|---|
| Program record: manifest, hierarchy, access, members, taxonomy, systems, cadence | new (storage) |
| Validate on save — the full build-time rule set, with errors against lines | port |
| Immutable versions, diff between versions, who/when/why | new |
| Compile to a resolved model, stored per version | port |
| Import from / export to a git repo | new |

### Assert compliance
| Feature | Where from |
|---|---|
| Plan — read-only diff, stored, linkable, "this is what apply would do" | port |
| Apply — queued, `-WhatIf` first, approval gate, prune strictly opt-in, resumable, one at a time per program | port + new |
| Audit — scheduled, findings stored as objects, zero-findings as the success condition | port |
| Findings over time: when it appeared, when it cleared, who cleared it, compliance trend | new |
| Waivers / accepted exceptions with an owner, a reason and an **expiry** | new |
| Notify on new drift — mail, Teams, webhook | Hub |
| Run record: who ran what, against which program version, what changed, immutable, exportable | new |
| Preflight (migration readiness) and its per-team reports | port |

### Reach and control
| Feature | Where from |
|---|---|
| MCP tools over the same operations, read tools unrestricted, write tools with destructive/idempotent hints | Hub pattern + new tools |
| Product permissions: `Governance.Read`, `.ReadWrite`, `.Apply`, `.Prune`, `.PersonalData` (UPNs and membership are personal data) | Hub |
| Tenancy: a tenant id on every row and every blob from the first line of code | new |
| Entitlement: free tier limits, paid tier, licence key for an installed instance | new |
| On-prem package: IaC, container, offline licence, no call-home, upgrade path | new |
| Operations: health per capability, per-organisation rate limiting against ADO, quotas, audit of our own actions | Hub + new |

## Risks, in the order I would worry about them

1. **Licence.** This repo is AGPL-3.0 and you are effectively its sole author (81 of
   85 commits). A closed-licence service built from this code needs an explicit
   relicence of your own work — which you can grant — and a DCO or CLA going forward
   so the next contributor doesn't make it impossible. If AGPL code ships inside the
   hosted service, AGPL §13 obliges a source offer to its users. Decide this before
   the first line of C#, because "we ported it so it's new code" is not a defence when
   the port is line-for-line.
2. **Blast radius.** `apply -Prune` deletes teams, repos and area paths. A SaaS with
   write access to a customer's organisation is a high-privilege system: approval
   gates, plan-before-apply enforced server-side, prune never a default, a per-tenant
   kill switch, and an immutable log. Expect an enterprise security review to be the
   gate on every deal — which is also the argument that sells the installed version.
3. **Long runs against a 20-minute ceiling.** `host.json` sets `functionTimeout` to
   20 minutes. A large apply, and certainly a two-org preflight gather, can exceed it.
   Needs chunking per resource type with a resumable run record, or Durable Functions,
   or a Container Apps job for the long tail. Design the run record first and the
   execution host second.
4. **ADO throttling.** ADR-002 chose targeted GETs over bulk fetches to avoid OOM, which
   multiplies call counts. One tenant's big audit must not starve another's: per-org
   token bucket, `Retry-After` respected, results cached per program version.
5. **Personal data.** This repo's rule is *no customer data, ever*. The service's rule
   is the opposite: it stores UPNs, team membership, organisation and project names. It
   therefore needs its **own repository**, its own privacy posture (retention, DPA,
   sub-processors, residency), and the Hub's `PersonalData` permission pattern applied
   from the start.
6. **Identity edges.** MSA-only users, organisations not backed by Entra, SP licence
   cost per organisation, and PCA-level permission for namespace writes. Any one of
   these can make a given customer un-servable; find out at connect time, not at apply
   time.
7. **Two rule engines.** Mitigated only by the shared conformance fixture. Treat a
   divergence between CLI and service as a build failure, not a bug report.
8. **Free-tier support load.** A free SaaS that writes to customers' ADO generates
   support conversations shaped like incidents. The read-only tier (validate, plan,
   audit) is cheap to support; write is not. Consider free = read-only, paid = apply.

## A possible shape

Work packages, not calendar. Each is one package of the Definition of Workflow kind.

| Phase | What ships | WKRs |
|---|---|---|
| 0 — decide and spike | the three decisions above settled in ADRs; connect-an-organisation and `doctor` as a service against a real org; tenancy and run-record shape | 2 |
| 1 — read-only service | program store with versions, compile, validate, plan, scheduled audit, findings, portal consoles, read MCP tools | 5–7 |
| 2 — write | apply with approval, prune opt-in, run records, concurrency, notifications | 3–4 |
| 3 — preflight | two-org gather, findings, rendered reports in the portal | 2–3 |
| 4 — commercial | entitlement and tiers, licence keys, installed-instance package and IaC, billing | 3–4 |
| Throughout | conformance fixture, docs/systems entry, architecture and browser tests | — |

Call it **15–20 work packages** to a product you could charge for, with Phase 1 the
long one because it carries the port. Phase 0 is small and answers whether the
identity story works at all — do not skip it, and do not start Phase 1 before it
lands.

## What I would not build

- **A form per resource type in v1.** Edit the YAML, validate hard, diff clearly. The
  authoring UI can come once you know which fields people actually change.
- **A second rules engine.** One evaluator set, one fixture, two front doors.
- **Live drift watching via ADO service hooks.** A scheduled audit is enough until
  someone pays for the difference.
- **A customer-facing portal for the customer's own teams.** The operator console
  comes first; "clients have no portal" is the Hub's own settled position.

## Open questions for Martin

1. Free tier = read-only (validate, plan, audit) and paid = apply? Or free includes
   apply for one organisation?
2. Storage-native authoring, or git-backed, or both (decision 2)?
3. Does the service live in the Hub repo as another capability, or in its own repo
   with the Hub platform packages consumed? Personal data and closed licence both
   argue for its own repo; the build machinery argues for the Hub's.
4. Is the PowerShell CLI still shipped and supported once the service exists, or does
   it become the on-prem/CI path only?
5. Does the installed version run in the customer's Azure subscription (our IaC,
   their tenant) or genuinely on-prem with no Azure? The second is a different product.

## Sources

Checked 2026-11-17, and worth re-checking before any of it is relied on:

- [Azure DevOps OAuth](https://learn.microsoft.com/azure/devops/integrate/get-started/authentication/azure-devops-oauth)
- [No new Azure DevOps OAuth apps beginning February 2025](https://devblogs.microsoft.com/devops/no-new-azure-devops-oauth-apps-beginning-february-2025/)
- [Use service principals and managed identities](https://learn.microsoft.com/azure/devops/integrate/get-started/authentication/service-principal-managed-identity)
- [Introducing service principal and managed identity support on Azure DevOps](https://devblogs.microsoft.com/devops/introducing-service-principal-and-managed-identity-support-on-azure-devops/)
- [About security, authentication, and authorization](https://learn.microsoft.com/en-us/Azure/devops/organizations/security/about-security-identity)
