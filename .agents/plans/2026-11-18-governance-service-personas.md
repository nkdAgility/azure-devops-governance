# Who the web governance service is for

Date: 2026-11-18
Status: **personas, as Martin named them** — five, in his words, worked through. Nothing
here is agreed beyond the five personas themselves; the gaps and the rights matrix are
my reading of what follows.

Origin: Martin, this session: *"I need you to create user personas: 1) Operator setting
up and configuring what the Project should look like … 2) A user wanting to add a tag /
permission / request access 3) a program member wanting to approve a user / tag /
permission / request 4) an auditor wanting to know if we are in compliance 5) an
operator approving changes to be made … deletes, renames, whatnot."*

Companion to [the assessment](2026-11-17-web-governance-service-assessment.md).

## What the five of them reveal

Two things the engine has no concept of today:

1. **Requests.** Personas 2 and 3 are a self-service loop — somebody who is not an
   operator asks for something, and somebody with authority says yes or no. Today's
   engine has no requests, no approvals and no notion of a person who may ask but not
   change. The whole of that is new product.
2. **Authoring is not releasing.** Persona 1 designs the structure; persona 5 lets a
   change reach Azure DevOps. The same human often does both, but they are different
   moments with different stakes, and the product should treat them as different rights.
   That settles open question 2 in the assessment (edit / publish / apply are at least
   three rights, not one) and answers open question 4 (what replaces the pull request:
   a request queue and an approval, recorded).

And one thing that falls out for free: **approval routing can follow the structure.**
The `admin` role is already delegated ownership of a node and its subtree. Whoever holds
admin on a node — or above it — is the person a request against that node goes to. No
second org chart to maintain.

The mechanism that keeps this one system rather than two: **a request is a proposed edit
to the draft**, carrying who asked, why, and which node it touches. Approving it applies
that edit to the draft; publishing and applying are unchanged. A tag request, an access
request and a new-team request are then the same object with different payloads.

---

## 1. The structure operator

*"Operator setting up and configuring what the Project should look like."*

A consultant or a platform lead who holds the shape of the delivery organisation in their
head: programs and products, structural nodes, portfolio nodes, delivery nodes. They are
fluent in the model and impatient with ceremony.

- **The moment.** A new program is being stood up, or a reorganisation has happened and
  the tree no longer matches the company.
- **What they are doing.** Laying out products and their sections; deciding what is a
  portfolio team, a structural team, a delivery team, an area attached to nothing;
  attaching repositories, pipeline and query folders; stamping systems; setting the
  cadence; declaring the roles once for the whole program.
- **What they see first.** The tree, and what each node resolves to — key, area path,
  team name, the groups that will exist.
- **They must not** have to hand-write the stored format, and must not be able to save
  something invalid: a refused edit is refused at the field, immediately, with the reason.
- **Missing today.** Nothing fundamental — this is the persona the engine already serves,
  moved to a browser.
- **Working when** they can lay out a product of a dozen teams without once asking "what
  will this be called in Azure DevOps?", because the preview already said.

## 2. The requester

*"A user wanting to add a tag / permission / request access."*

An engineer, a tester, a product person. They do not know what a structural node is and
should never need to. They have hit a wall: they cannot push to a repository, the tag
they need does not exist, their new joiner cannot see the board.

- **The moment.** Mid-task, blocked, mildly annoyed. They will spend about ninety seconds
  on this before going to find someone on Teams instead — which is the behaviour the
  product is competing with.
- **What they are doing.** Asking for one of a handful of things: to join a team's
  contributors, a tag added to the sanctioned list, access to a repository, somebody added
  to their team.
- **What they see first.** A short form with the thing they want, a required *why*, and an
  optional *until when* — and then, honestly, a status.
- **They must not** be able to change anything, see anyone else's personal data, or be
  told "ask your administrator" with no idea who that is. The product knows who holds
  admin on that node; it should say so and route it.
- **Missing today.** All of it. There is no requester in the engine's world.
- **Working when** the request reaches the right person without the requester knowing who
  that is, and they are told what happened without having to come back and look.

## 3. The program steward

*"A program member wanting to approve a user / tag / permission / request."*

Holds `admin` on a node or above it: a product owner, a platform lead, a program manager.
Not a full operator — they may not restructure the program — but they own who gets what
inside their part of it.

- **The moment.** A notification, or the queue on their own page. They have five minutes
  between meetings and several requests waiting.
- **What they are doing.** Deciding. For each request: who asked, why, what it would
  change in the program, what it affects if approved, whether it should expire.
- **What they see first.** The queue, newest first, each row readable without opening it.
- **They need** the consequence stated, not the mechanism: "Ana joins Ledger
  contributors — she can push to 2 repositories and the next apply adds her", not a diff
  of a YAML fragment. And they need to decline with a reason the requester will read.
- **They must not** be able to approve something that would be refused anyway — the
  check runs before the decision, not after it.
- **Missing today.** All of it, and the notification that gets them there.
- **Working when** a request is answered the same day, with a reason, by the person the
  structure already says owns that node.

## 4. The auditor

*"An auditor wanting to know if we are in compliance."*

Internal audit, a client's security function, or Martin preparing for a review. Reads;
changes nothing; distrusts summaries.

- **The moment.** A review, a certification, an incident, or a board question.
- **What they are doing.** Establishing three things: are we compliant now, were we
  compliant at a date in the past, and who decided the exceptions.
- **What they see first.** Per program: compliant or not, how many deviations, how long
  the oldest has been open — then one click to every finding with its first-seen date and
  the published version it was measured against.
- **They need** waivers with an owner, a reason and an expiry; the trail of who approved
  what and who applied it; and an export they can take away. Point-in-time matters:
  "show me October" must be answerable from stored versions and stored runs, not
  reconstructed.
- **They must not** be able to change a finding, waive anything, or be shown a number
  without its provenance. Personal data is a separate right — an auditor who needs names
  gets them deliberately, not by default.
- **Missing today.** Findings over time, waivers, the approval trail, export, and
  point-in-time. The engine produces a verdict per run and keeps nothing.
- **Working when** they can answer their own questions without asking an operator to run
  anything for them.

## 5. The release operator

*"An operator approving changes to be made… deletes, renames, whatnot."*

Often the same person as persona 1, in a different and more serious moment: the one where
something irreversible happens in a live organisation.

- **The moment.** A plan is ready, and it includes things that take something away —
  a member removed, a team renamed, an orphan deleted.
- **What they are doing.** Reading the plan, deciding what they will allow, and carrying
  the consequence.
- **What they see first.** What changes, grouped, in the model's own words — and the
  removals described in sentences before any button.
- **They need** every destructive change named and acknowledged separately; prune off
  unless they deliberately tick it; the refusal of anything the identity cannot do rather
  than a half-finished apply; and a record of their approval that nobody can edit
  afterwards.
- **They must not** be able to approve a stale plan, run two applies against one program
  at once, or hand this decision to an agent.
- **Missing today.** The approval gate and the immutable record. `-WhatIf` exists; the
  deliberate, recorded yes does not.
- **Working when** nobody is ever surprised by what an apply did, and the record answers
  "who said this was alright" a year later.

---

## What each may do

| | Read | See names | Request | Edit the draft | Approve a request | Publish a version | Apply | Prune |
|---|---|---|---|---|---|---|---|---|
| Structure operator | ✓ | ✓ | — | ✓ | ✓ (own subtree) | ✓ | by right 5 | — |
| Requester | own team | — | ✓ | — | — | — | — | — |
| Program steward | own subtree | ✓ | ✓ | — | ✓ | — | — | — |
| Auditor | ✓ | deliberate | — | — | — | — | — | — |
| Release operator | ✓ | ✓ | — | — | — | ✓ | ✓ | ✓ with a tick |

Read as: the rights the product needs, not a role list to implement as drawn. The
interesting line is the requester's — the only persona who can make something happen
without being able to change anything.

## What this adds to the build

The assessment's phases do not contain personas 2 and 3 at all. On its shape, this is a
phase of its own, after write and before the commercial work:

| Ships | Why it is not optional |
|---|---|
| A request: a proposed edit to the draft, with requester, reason, target node and optional expiry | without it, the only people the product serves are operators, and every other request goes to Teams |
| Routing to whoever holds admin on the node or above | the structure already knows; nothing else has to |
| A steward queue, with the consequence in words and a reason required to decline | an approval nobody understands is a rubber stamp |
| Notification both ways, and "my requests" for the asker | the ninety-second attention budget |
| The approval trail, immutable, exportable, queryable by date | persona 4 cannot do their job without it |

Call it **3–5 work packages**, and note that it changes what the free tier is for: a
read-only tier that cannot accept a request is not much of a product for personas 2 and 3.

## What is drawn, and what is not

On the canvas (https://claude.ai/artifact/ToJBadHAj9JeMfz4W98yRE):

| Persona | Screens |
|---|---|
| 1 — structure operator | Programs, Structure editor, Add a node, Roles, Members — **drawn** |
| 2 — requester | Ask for something — **drawn.** Four asks, a required *why*, an optional *until when*, "if this is approved" in four steps, and My requests showing waiting / approved-and-live / declined-with-the-reason |
| 3 — program steward | Approvals — **drawn.** The queue oldest-first, one request open with what would change and what would not, the checks that ran before the decision, the expiry choice, approve or decline-with-a-reason, and recently decided |
| 4 — auditor | Findings and waivers, plus Compliance over time — **drawn.** Month by month, point-in-time from stored runs, waivers with owner and expiry, the trail of who did what, and an evidence export containing the published YAML itself. A trend *graph* is still a table |
| 5 — release operator | Plan, Apply, Runs — **drawn**, including a run record that names the plan, the approval, the identity used and what was refused |

Two things the drawing settled, which were not obvious before it:

- **The requester gets their own chrome.** Their sidebar holds asking and nothing else,
  and says so in a sentence. Who you are should be legible from the navigation rather
  than discovered by finding every button disabled.
- **The requester needs the consequence too**, not just the approver: what they would
  gain, who decides, when it goes live, and when it ends. The screen tells them before
  they send it, which is also the cheapest way to stop requests nobody meant to make.

All five are now drawn, across twenty-three screens. What the last pass added, beyond the
auditor's own pages: Tags, Cadence, the stored document, Versions, Runs, People (the
rights of all five personas as a matrix) and How it runs (the installed instance).

Two things worth keeping from drawing the auditor. **Point-in-time has to be a lookup,
not a recomputation** — the version and the run are both stored, so "were we compliant on
30 September" is answered from what was recorded then, and any design that recomputes it
from today's rules is answering a different question. And **the evidence export carries
the published YAML itself**, not a report about it, so a third party can check our
arithmetic rather than trusting our summary.

What remains undrawn is detail rather than substance: a trend graph, notification emails,
first sign-up, empty and error states, and the phone width.
