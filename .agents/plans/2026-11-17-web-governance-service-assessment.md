# A web governance service — assessment

Date: 2026-11-17
Status: **assessment only** — nothing is agreed, nothing is built, no ADR follows from
this yet. Written from the engine as it stands at `274d292`.

Origin: Martin asked what it would take to build a web version of this engine on
Storage + Functions with the Hub portal's front end, and what features it needs.

Correction, same session (Martin): **the Hub is a reference ONLY. This is a whole new
system.** An earlier draft of this file costed the work as a capability inside the Hub's
API host, reusing its kernels. That was wrong and is gone. This system has its own
repository, its own solution, its own Functions host, its own portal, its own storage
and its own build; what it takes from the Hub is the *architecture*, not the code.

Second correction, 2026-11-18 (Martin): **both the PowerShell engine and the YAML config
are replaced.** The new system is Azure Functions with a front end and an MCP; the
governed structure is data it holds, authored through its API by a person or an agent.
The YAML survives, but only as the system's **own stored format**: a program is a YAML
document in the storage account, and the same format serves import and export. What goes
is the PowerShell module, the `-ProgramsRoot` on a disk somewhere, the customer's
repository as the source of truth, and any second implementation to stay compatible
with. Two of the three "gating decisions" below assumed the module and the authored
repository survive; they do not, and those sections are rewritten.

## What Martin set (recorded, this session)

| Decision | Words |
|---|---|
| Data | Storage Account |
| API / MCP | Azure Functions |
| Front end | the same as the Hub portal |
| Relationship to the Hub | reference only; a whole new system |
| What it replaces | the PowerShell engine and the authored YAML repository — completely |
| What the YAML becomes | the system's stored format in the storage account, and its import/export format |
| Its faces | a front end and an MCP, both clients of the one API |
| Commercial shape | a **free SaaS** that connects to **any** Azure DevOps organisation; **closed licence**; we run the governance system as a service |
| Enterprise shape | some customers will want **their own version installed**, and that is **offered at a price** |

Everything below is my reading of what follows from those six lines.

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

That is the asset, and it is the *rules*. A web product does not need new compliance
rules; it needs these rules to run somewhere else, for someone else, on a schedule,
with a history — and it needs an entire product around them that does not exist yet.

## What we take from the Hub, and what we do not

**Taken: the architecture, as a rule set.**
`platform/context/20-guardrails/core/architecture-rules.md` is the thing worth copying —
five perspectives, each with a definition and numbered rules, plus the API and MCP
doctrine. The ones that will shape this system most directly:

| Rule | What it forces here |
|---|---|
| Host-type unit | every capability is `{Capability}.Core` (pure) / `.Storage` (tables, blobs) / `.Service` (HTTP, jobs), plus `{Capability}.{Vendor}` where it calls an outside service — so the Azure DevOps REST client is an **adapter project**, behind a port its Core declares |
| H1 / C1 | the compiler and the evaluators are pure: no `Azure.*`, no HTTP, no SDK. This is exactly how the PowerShell engine is already split, so the port lands naturally |
| H10 | a secret reaches the app only as a versionless Key Vault reference resolved by the app's own runtime identity — the rule that decides how customer credentials are held |
| M1–M3 | one composer references everything; no capability references a peer; kernels hold shared mechanism |
| A1 / A4 / MC1–MC7 | the API is the complete, granular set of operations; the portal and the MCP are both *clients* of it and hold no rule; every MCP tool declares read-only / destructive / idempotent / open-world so the operator's client asks before a write |
| V7 | a person's action does its work in the request; only an action that cannot finish in the request goes through the Jobs kernel's queue and returns Pending with a request id. `apply` is that action |
| V8 | one-off data changes are hand-run idempotent scripts, never API routes or MCP tools |
| V5 + `ui-degradation-rules.md` | an unconfigured slice fails closed and the host still starts; a control that waits on a response is never hidden when it fails — visible, disabled, with the reason |
| S1 | the listing of `system/` is the capability inventory |

Also worth copying as *approach*: architecture tests that assert the reference rules
from the `.csproj` files on every build; a `docs/systems/<name>.md` page per capability
with surface and seam catalogs; build-as-a-plan (target → action → step, each writing a
per-commit audit, an action refusing to run before its predecessor passed); and the
portal shape — Blazor WASM on Static Web Apps, a shell owning navigation and session,
feature slices lazy-loaded, browser checks per slice.

**Not taken: the code.** Nothing is shared, nothing is referenced, no package is
consumed. The Hub's own rule M4 says its kernels are never packed, so they were never
shareable in the first place — and its kernels are built around *his estate's* accounts,
personas and scopes, which is the wrong model for a system whose unit of isolation is a
paying customer's tenant. Copying patterns by hand and accepting divergence is the
correct call; the shared artefact between the two systems is the rule set, not a binary.

The honest consequence: **the platform is now work.** Everything in this list is a thing
this system must build for itself.

| Must build | Why it is not free |
|---|---|
| Sign-in and sessions | customer-tenant identity, not the estate's account model |
| Permissions kernel | a catalog, grants, roles and history of its own |
| Jobs kernel | queue + timer, action queue returning Pending with a request id (V7) |
| Mail / notifications kernel | drift alerts, consent-expiry warnings |
| Health, telemetry | per-capability health, App Insights composition |
| MCP tool options kernel | the read/write hint helper MC6 requires |
| Portal shell | navigation, session, failure notices, refusals, appearance, lazy slices |
| Build and release | build-as-plan, gates, versioning, environments/rings |
| Infrastructure | storage accounts, Key Vault, Functions, Static Web Apps, per-tenant isolation, and the same IaC reused for an installed instance |
| Tenancy | a tenant id on every row and every blob, from the first line of code |

## A capability inventory

What `system/` should read as. Six domain slices and eight kernels; each domain slice is
Core + Storage + Service, a portal slice, MCP tools and a docs page.

| Capability | Owns |
|---|---|
| `Tenancy` | the customer account, its people, its tier |
| `Connections` | an Azure DevOps organisation connection: identity mode, consent, verification — `doctor` as a first-class record |
| `Programs` | authored program content, immutable versions, validation, the resolved model |
| `Compliance` | runs (plan, apply, audit), their records and their output |
| `Findings` | drift over time, waivers with owners and expiry |
| `Preflight` | two-org readiness gathers, findings and reports |
| Kernels | `Auth`, `Accounts`, `Permissions`, `Jobs`, `Mail`, `Health`, `Telemetry`, `Mcp` |
| Later | `Licensing` (tiers, licence keys for installed instances) |

The Azure DevOps REST client is `Connections.AzureDevOps` — one vendor adapter, behind
ports declared by the Cores that need it. It is the single most reusable piece of the
port and the one most worth getting right first.

## The three decisions that gate everything

### 1. What happens to the engine

It is not ported and not shipped. The rules are expressed **once**, in C#, inside the
new system: validation and resolve in `Programs.Core`, the compliance evaluators in
`Compliance.Core`, the REST calls in the `Connections.AzureDevOps` adapter. This
repository's module stops being a product and becomes two things: the written
specification of the rules while they are re-expressed, and legacy for as long as a live
engagement still runs it.

Cost is unchanged — ~3,000 lines of C# for validate + resolve + evaluate + REST client,
plus ~1,500 of tests — but the dual-maintenance burden the earlier draft assumed is
gone, and with it the conformance fixture as a standing contract. The reconciler's shape
re-expresses cleanly (it is already check-then-create-or-correct per resource type); the
ACL and security-namespace code is the fiddly part, and live-organisation testing there
is unavoidable.

`tests/fixtures/programs/odyssey/` keeps a job, a smaller one: **the cutover corpus.**
Import it, resolve it, and assert the desired state matches what the module produces
today — once, to prove the re-implementation, not forever to keep two engines aligned.
The risk this removes is divergence; the risk it leaves is cutover, which is a schedule
problem rather than an architecture one.

Rejected alternative: orchestrate the existing PowerShell engine as a container job
behind the Functions API. Faster to a demo, but every run is a process boundary with no
typed result, the installed version gains a second runtime, ports, hooks, health and MCP
hints cannot reach inside it — and it keeps alive exactly the thing being replaced.

### 2. What the program is, now that it is not a repository

Settled by Martin: a program is a **YAML document the system stores** in the storage
account. The same format is what import and export speak, so a program can arrive from
today's authored files and leave again as files.

What that fixes, and what it costs:

- **The API is the only writer.** A person in the front end and an agent over MCP both
  edit through the same operations, and an invalid document is refused with a named
  reason rather than failing later in a build. The validation rules move from "run the
  compiler over a folder" to "the write is refused".
- **Versions are blobs.** Publishing mints an immutable copy with who, when and why; a
  run names the version it ran; a diff is between two stored versions. The sentence that
  replaces "the file in git is truth" is: *the published version is truth, and nothing
  is ever measured against an unpublished draft.*
- **Git is not a source of truth.** No repository connection, no webhook, no
  pull-request flow. That is the real loss: the review gate came free with git and now
  has to exist in the product. Open question 4 below.
- **YAML stays readable by a human**, which matters more than it sounds: it keeps the
  export honest, keeps the installed version inspectable, and means the front end can
  show the document when someone wants to see it rather than click through it.

### 3. How the service reaches a customer's Azure DevOps

The crux, and the thing most likely to decide whether a free tier is viable.

- Azure DevOps enforces **its own permission model**: whatever identity we use must be a
  member of the customer's organisation with real ADO permissions — Project Collection
  Administrator for the security-namespace writes `apply` makes. Today's `doctor` probe
  is exactly the right onboarding wizard for this, which is why `Connections` owns it.
- **Service principals** can be multi-tenant, but ADO needs a service principal instance
  in the organisation's own tenant, and **each SP counts as a licence in each
  organisation it joins**. That is a real per-customer cost on a free tier.
- **Delegated Entra tokens** (the operator signs in, consents, we call as them) carry the
  human's real permissions, store no secret, and attribute every change to a person —
  which is what an audit trail wants. They need a present user, or a stored refresh
  token, which is its own risk.
- **Azure DevOps' own OAuth app model is closing**: new registrations stopped in 2025,
  retirement signalled for 2026 with no published date. Entra ID OAuth is the path and
  all ADO REST APIs accept Entra tokens. Edges: Entra apps do not yet cover
  Microsoft-account-only users for the ADO resource, and re-consent is expected rather
  than a silent swap. **Verify before committing** — this was a web search, not a
  Microsoft commitment.

**Recommendation: delegated Entra token for anything interactive (validate, plan,
apply), a per-tenant service principal for anything scheduled (audit, drift
notification), and a PAT in Key Vault as a reluctant third mode** for organisations
that forbid both — held per H10, as a versionless Key Vault reference resolved by the
app's own runtime identity, never a setting value. Mode resolution is first-class; the
engine already has `Resolve-AdoAuthMode`, so the idea survives the port.

## Features the product needs

"Where from" reads: **port** — the rule exists in the PowerShell engine and must be
written again in C# (the module itself is not carried over) — **platform** (a kernel
this system must build), **new** (does not exist anywhere yet).

### Connect and verify
| Feature | Where from |
|---|---|
| Connect an organisation: tenant, consent, identity mode, verify reach | new |
| Permission preflight — `doctor` as a wizard, naming each missing ADO permission and who must grant it | port + new UI |
| Re-verify on a schedule; warn before a consent or PAT lapses | platform (jobs, mail) |

### Author and compile
| Feature | Where from |
|---|---|
| The program document: connection, hierarchy, access, members, taxonomy, systems, cadence — one stored YAML document per program | new |
| Every edit is an API operation; an invalid write is refused with a named reason, in the front end and over MCP alike | port |
| Publish a version: an immutable copy, attributable, diffable against the last | new |
| Resolve a published version into the desired state, stored beside it | port |
| Import a program from today's authored files; export it back as the same YAML | new (a one-time importer, so a script, not a route — rule V8) |
| Review a change before it is published — whatever replaces the pull request | new |
| A request: a proposed edit to the draft, carrying who asked, why, which node and an optional expiry | new |
| Routing to whoever holds `admin` on that node or above, a steward queue stating the consequence, and notification both ways | new |

### Assert compliance
| Feature | Where from |
|---|---|
| Plan — read-only diff, stored, linkable | port |
| Apply — through the action queue (V7), `-WhatIf` first, approval gate, prune strictly opt-in, resumable, one at a time per program | port + new |
| Audit — scheduled, findings as objects, zero findings as the success condition | port |
| Findings over time: when it appeared, when it cleared, who cleared it, trend | new |
| Waivers with an owner, a reason and an **expiry** | new |
| Notify on new drift — mail, Teams, webhook | platform |
| Run record: who, which program version, what changed, immutable, exportable | new |
| Preflight and its per-team reports | port |

### Reach and control
| Feature | Where from |
|---|---|
| MCP tools shaped around operator outcomes, with MCP parity and write hints (MC1–MC7) | platform + new tools |
| Permissions: `Governance.Read`, `.ReadWrite`, `.Apply`, `.Prune`, `.PersonalData` (UPNs and membership are personal data) | platform |
| Tenancy on every row and blob | new |
| Entitlement: free-tier limits, paid tier, licence key for an installed instance | new |
| Installed-instance package: IaC, container, offline licence, no call-home, upgrade path | new |
| Operations: per-capability health, per-organisation rate limiting against ADO, quotas, audit of our own actions | platform + new |

## Risks, in the order I would worry about them

1. **Licence.** This repo is AGPL-3.0 and you are effectively its sole author (81 of 85
   commits), so you can relicence your own work — and since nothing from here ships
   inside the service, the exposure is narrower than the earlier draft assumed. It is
   not zero: a line-for-line translation of AGPL code is a derivative work, and reading
   the module while writing the C# is exactly how that happens. Settle it before the
   first line — your own relicence, in writing — and take a DCO or CLA going forward so
   the next contributor cannot make it impossible.
2. **Blast radius.** `apply -Prune` deletes teams, repos and area paths. A service with
   write access to a customer's organisation is high-privilege: approval gates,
   plan-before-apply enforced server-side, prune never a default, a per-tenant kill
   switch, an immutable log. Expect an enterprise security review as the gate on every
   deal — which is also what sells the installed version.
3. **A whole platform before the first governance feature.** This is the cost of the
   correction: sign-in, permissions, jobs, mail, health, the portal shell, the build and
   the infrastructure all come before `plan` can be shown to anyone. Sequence it so one
   thin slice goes end-to-end first (connect an organisation and verify it) rather than
   building kernels for their own sake.
4. **Long runs against a 20-minute ceiling.** A large apply, and certainly a two-org
   preflight gather, can exceed a Functions timeout. Chunk per resource type with a
   resumable run record, or Durable Functions, or a container job for the long tail.
   Design the run record first and the execution host second.
5. **ADO throttling.** ADR-002 chose targeted GETs over bulk fetches to avoid OOM, which
   multiplies call counts. One tenant's audit must not starve another's: per-org token
   bucket, `Retry-After` respected, results cached per program version.
6. **Personal data.** This repo's rule is *no customer data, ever*. The service's rule is
   the opposite: UPNs, team membership, organisation and project names. Hence its own
   repository, its own privacy posture (retention, DPA, sub-processors, residency), and
   a `PersonalData` permission from the start.
7. **Identity edges.** MSA-only users, organisations not backed by Entra, SP licence cost
   per organisation, PCA-level permission for namespace writes. Any one can make a
   customer un-servable; find out at connect time, not at apply time.
8. **Cutover.** Live engagements run the module today. Until the service covers what
   they use, both exist — not as two maintained engines, but as an old tool still in
   someone's hand. Name the last engagement that must move, import its program as the
   cutover corpus early, and resist adding features to the module in the meantime.
9. **Free-tier support load.** A free SaaS that writes to customers' ADO generates
   support conversations shaped like incidents. Read-only (validate, plan, audit) is
   cheap to support; write is not. Consider free = read-only, paid = apply.

## A possible shape

Work packages, not calendar.

| Phase | What ships | WKRs |
|---|---|---|
| 0 — decide and spike | the three decisions in ADRs; repo, solution and architecture tests; `Connections` end-to-end against a real organisation, proving the identity story | 3 |
| 1 — platform foundation | sign-in and sessions, tenancy, permissions, jobs, health, telemetry, mail, portal shell and navigation, build-as-plan, IaC and environments | 6–9 |
| 2 — programs and read-only compliance | the program document and its versions, validation on write, resolve, plan, scheduled audit, findings, the consoles, read MCP tools, and the importer — carries the re-expressed rules | 6–8 |
| 3 — write | apply through the action queue, approval, prune, run records, concurrency, drift notifications | 3–4 |
| 4 — requests and approvals | the request as a proposed edit, routing by `admin`, the steward queue, notification both ways, the approval trail | 3–5 |
| 5 — preflight | two-org gather, findings, rendered reports in the portal | 2–3 |
| 5 — commercial | entitlement and tiers, licence keys, installed-instance package, billing | 3–4 |
| Throughout | the cutover corpus, docs/systems pages, architecture and browser tests | — |

**26–37 work packages** to something you could charge for. Phase 1 is the price of a new
system and buys no governance feature on its own; Phase 2 is the long one because it
carries the rules. Phase 0 is small and answers whether the identity story works at all —
do not skip it, and do not start Phase 1 before it lands.

## What I would not build

- **A form per resource type in v1.** Edit the YAML, validate hard, diff clearly. The
  authoring UI can come once you know which fields people actually change.
- **A second rules engine.** One evaluator set, one fixture, two front doors.
- **Live drift watching via ADO service hooks.** A scheduled audit is enough until
  someone pays for the difference.
- **Kernels richer than the first slice needs.** Build Permissions and Jobs to the
  shape `Connections` and `Compliance` actually require, and let them grow.

## UX sketch (2026-11-18)

Ten screens on a design canvas, in four rows, to make the shape discussable. The first
version of this sketch drew the front end as a file browser over `hierarchy.yaml` with
line-numbered errors — the CLI with a sidebar — which Martin rejected. These screens
assume the model above instead: the system holds the program, the API is its only
writer, and the front end and the MCP are two faces of it.

| Row | Screens |
|---|---|
| Connect | Overview · Connect an organisation · Verify access |
| Author | Programs · **Structure editor** · **Add a node** · **Roles and permissions** · **Members** · Plan |
| Assert | Apply · Findings and waivers · Preflight readiness |
| Reach | **MCP** |
| Ask and approve | **Ask for something** · **Approvals** |
| The rest of the program | **Tags** · **Cadence** · **The stored document** · **Versions** |
| Evidence | **Compliance over time** · **Runs** |
| Running it | **People** · **How it runs** (the installed instance) |

**Twenty-three screens.** Every number on them is invented; the *model* is not — node
kinds, role names, permission levels, group naming, cadence rules and tag dispositions
all come from `tests/fixtures/programs/odyssey/`. Commercial terms appear as
placeholders, never as proposals.

**Vocabulary (Martin, 2026-11-18).** The first drawing used the engine's internal words
and he rejected them: *"The structure is not using the approved wording. I have no idea
what you mean by 'section' or 'sideload'."* The approved wording, which every screen now
uses, is **program → product → portfolio node / structural node / delivery node**, plus
an **area node** for governed structure with no team. What the engine calls a sideload is
written as *"also shown on another team's board"*, with "that board gains the area and
nothing else: no authority, no access, no membership" beside it; `scope: future` is
**planned**. The structure screen carries a legend defining all of them, because a word
nobody can define is a word that will be misused.

Brand is the naked Agility core with the Hub portal's layout: Bootstrap-weight cards and
tables, a light sidebar with a purple active rule, purple headings, blue links, orange
for warning, a dark red reserved for destruction.

Rules the screens assert — design positions, not settled decisions:

| In the UI | The rule it asserts |
|---|---|
| The structure is a tree of nodes with an inspector, not a document in a text box | the front end edits the program through the API; nobody hand-writes the stored format |
| A refusal sits on the field that caused it, saying what was not saved | validation happens on write, so there is nothing to "build" and no line number to point at |
| A node's code is shown and cannot be edited | the code is the identity a rename survives |
| "What the system stores" shows the YAML read-only, with Export beside it | the stored format is one document in the storage account, and it is also the import/export format — readable, but not the editing surface |
| A program has a published version and a draft, and the draft cannot be published while a refusal stands | nothing is ever measured against a draft |
| Programs offers import-once and export-always, and no repository connection | git is not a source of truth; leaving is not a migration project |
| Identity is step 2 of connecting, before anything else | the identity mode decides what can be scheduled and whose name is on a change, so it is a first-class choice, not a settings page |
| Verify access lists every permission with "if it stays missing" | today's `doctor` probe becomes the onboarding wizard; a missing permission narrows the product rather than blocking it |
| Plan carries a read-only badge and a "nothing here has happened" line | the plan/apply boundary is stated, not implied |
| Prune is an unticked box on both the plan and the approval, and absent from the MCP | never on by default, twice — and never an agent's decision |
| The approval names the removals in words before the button | a destructive change is described, not counted |
| Apply shows steps, a log and a request id, and refuses what it cannot do | a long action goes through the job queue and returns Pending; refuse rather than half-finish |
| A finding carries first-seen, an age and the published version it was measured against | drift over time, not a snapshot |
| A waiver requires an owner, a reason and an expiry | no permanent exceptions; the finding returns with its original date |
| Preflight separates "gathered 4 days ago" from "re-analyse offline" | the data-then-analysis split is visible to the operator |
| One prose block in the preflight report, marked as the only hand-written part | the renderer owns every table |
| The MCP page lists tools by the outcome they reach, with their write hints and the permission each needs | the agent face reaches what the front end reaches, with the same permissions and refusals, and holds no rule of its own |
| History rows are marked "(via MCP)", refusals included | one history whichever face acted; a refused attempt is worth recording |
| Adding a node previews the key, the area path, the team name and the groups before anything is saved, and says what apply would create | the resolved model is visible while authoring, not after a build |
| The key is built from the chain of short codes and cannot be edited | a name can change; the identity a rename survives cannot |
| Roles are set once for the whole program — never on a team, never on a person | permissions are a catalogue; a team is where people are named, not where rights are decided |
| `admin` is labelled structural authority and sits apart from the team-administrator role | the two authorities the engine distinguishes stay distinct in the UI |
| Every membership entry carries a reason, and an expiry where there is one | access is explained and time-bounded, for whoever reads it a year later |
| Nothing is removed while any desired person cannot be resolved | a typo can never strip a group |
| An Entra group can be listed but is never created, edited or emptied | we manage Azure DevOps groups and their membership, and stop there |
| Program-wide levers (read-only rollout, curated creation) say "this reaches every team at once" | a blast radius is stated before it is chosen |
| The requester's sidebar holds asking and nothing else, and says changing is someone else's job | who you are is legible in the navigation, not discovered through disabled buttons |
| The request form asks *why* (required) and *until when* (optional, and pressed) | the reason is what an auditor reads a year later; the expiry is what stops access outliving the work |
| "If this is approved" spells out what the requester would gain, who decides, and when it goes live | the person asking is told the consequence too, not just the person deciding |
| A requester sees their own access and no one else's | personal data is not a side effect of asking for something |
| The requester is told when it is **live**, not only when it is approved | approval is not the event they care about |
| The steward's panel states what would change *and* what would not | an approval nobody understands is a rubber stamp |
| Checks run before the decision, and a request that cannot be approved says so in the queue | never ask someone to approve what the API would refuse |
| Declining requires a reason, and the requester reads it | a silent no sends them to Teams, which is what this is competing with |
| "Approving edits the draft, not Azure DevOps" is on the approve panel | approval, publication and apply stay three separate acts |
| Requests are routed by whoever holds `admin` on the node or above, and the sidebar says why it came to you | the structure already knows who owns what; no second org chart |
| The structure screen carries a legend defining every node kind in one line | internal vocabulary is not a UI; a word nobody can define gets misused |
| Tags have exactly three states — sanctioned, on their way out, or undecided | there is no "tolerated"; the audit knows only the sanctioned list |
| The cadence screen shows generated dates, and says the window slides without an apply | nobody types a sprint date, and rolling upkeep is not drift |
| Old iterations are stated as never touched, even with prune on | what a team has planned stays planned |
| Versions are compared in the program's own terms, never as text | reading a text diff is how mistakes get approved |
| A run record names the plan, the approval, the identity used and what was refused, and says it cannot be edited | "who said this was alright" has to be answerable a year later |
| Compliance answers a past date from stored runs and versions, not by recomputing | point-in-time is a lookup, or it is a guess |
| The evidence export contains the actual published YAML, not a description of it | someone else can check our arithmetic |
| Product rights (edit / approve / publish / apply / delete) are separate from Azure DevOps permissions, and delete is never inherited | the two permission models stay distinct on purpose |
| The installed instance states what it sends us: nothing, licence checks included | a governance tool that phones home is a governance problem |

Canvas: https://claude.ai/artifact/ToJBadHAj9JeMfz4W98yRE (private).
Still not drawn: the compliance trend as a graph (the month-by-month table stands in for
it); notification emails; signing up an account for the first time; empty and error
states; and the phone width. Every persona now has the screens their job needs.

## Personas (2026-11-18)

Martin named five: the structure operator, the requester, the program steward, the
auditor, and the release operator. They are worked through in
[2026-11-18-governance-service-personas.md](2026-11-18-governance-service-personas.md),
which adds two things this assessment did not have — a **request and approval loop** for
people who are not operators, and the split between **authoring** a change and
**releasing** it — and sizes them at 3–5 further work packages.

## Open questions for Martin

1. Free tier = read-only (validate, plan, audit) with apply as the paid line? Or does
   free include apply for one organisation?
2. Who may edit a program, who may publish a version, and who may apply one — one role,
   or three?
3. Name and home: new repository, and what the module prefix is —
   `NKDAgility.Governance.API.{Capability}.*` and
   `NKDAgility.Governance.Portal.{Capability}`, or something shorter? S1 means the
   listing of `system/` is the inventory, so this is worth one minute now.
4. How is a change reviewed before it is published, now that there is no pull request?
   Answered in part by the personas: an approval in the product, routed by the `admin`
   role. Still open — does *publishing* itself need a second pair of eyes, or is the
   approval of each change enough?
5. Does the MCP **author** structure as well as operate it ("add a delivery team under
   Payments"), or is authoring a human surface and the MCP only plans, audits and
   reports?
5. Does the installed version run in the customer's Azure subscription (our IaC, their
   tenant) or genuinely on-prem with no Azure? The second is a different product.
6. Does any Hub mechanism get *extracted* into a shared package later (the MCP tool
   options helper, the build-as-plan runner), or is reference-only permanent?

## Sources

Checked 2026-11-17, and worth re-checking before any of it is relied on:

- [Azure DevOps OAuth](https://learn.microsoft.com/azure/devops/integrate/get-started/authentication/azure-devops-oauth)
- [No new Azure DevOps OAuth apps beginning February 2025](https://devblogs.microsoft.com/devops/no-new-azure-devops-oauth-apps-beginning-february-2025/)
- [Use service principals and managed identities](https://learn.microsoft.com/azure/devops/integrate/get-started/authentication/service-principal-managed-identity)
- [Introducing service principal and managed identity support on Azure DevOps](https://devblogs.microsoft.com/devops/introducing-service-principal-and-managed-identity-support-on-azure-devops/)
- [About security, authentication, and authorization](https://learn.microsoft.com/en-us/Azure/devops/organizations/security/about-security-identity)
