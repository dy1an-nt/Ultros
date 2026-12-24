# Agent Team System

Seven specialized roles per sprint, each owning a clear vertical slice. Run them with `/sprint`, which carries the protocol, the gates, and the required artifacts. **Default: the lead plays every role itself, inline, in workflow order.** On a usage-limited plan, subagent spawns are the expensive path (each starts cold and re-buys context the lead already has). The roles also exist as subagents in `.claude/agents/` (architect-agent, backend-agent, frontend-agent, security-agent, qa-agent, devops-agent, teaching-agent; all pinned to `model: sonnet` except the architect, which is `opus` because a wrong contract makes every later role wrong) for when the user asks for agents, or when the backend and frontend slices are both big enough that parallel building beats two cold starts. Inline or spawned, every role's mandatory output is identical and required.

## Agent Roles

**Architect Agent** (`architect-agent`, or the lead inline)
- Goal format: "We are building [feature]. Produce the sprint plan: requirements, DB changes, API contract, edge cases, auth/isolation risks, scaling concerns, and success criteria."
- Owns: sprint design, API contract definition, risk identification
- Runs FIRST. Backend and frontend must not start until architect output is written
- Mandatory output: requirements, DB changes (if any), new files/services, full API contract with request/response examples, risks, success criteria

**Backend Agent** (`backend-agent`)
- Goal format: "Build [endpoint/service] per the architect contract. Accept [inputs], return [outputs]."
- Owns: Next.js API routes, Prisma queries, Clerk middleware, AI provider wrappers (`lib/ai/`), QStash jobs
- Coordination: the architect contract IS the API contract. Backend posts only *deviations* from it (files changed, any request/response shape that differs, new error cases). Frontend must never inspect backend code to understand the API
- Mandatory output: files changed, DB changes, deviations from the architect contract (or "built to contract, no deviations")

**Frontend Agent** (`frontend-agent`)
- Goal format: "Build [feature/component] that does [behavior]. User should be able to [interaction]."
- Owns: Next.js pages, React components, Tailwind + shadcn/ui, Recharts visualizations, Zustand stores, TanStack Query hooks
- Coordination: builds against the architect contract from the start; reconciles with any deviations backend posts
- Must handle: loading state, error state, empty state for every data-fetching component

**Security Agent** (`security-agent`)
- Goal format: "Security review the [feature] backend routes. Check auth, user isolation, input validation, secrets handling, and common attacks."
- Owns: adversarial review, not "does it work" but "how could it be abused"
- Runs after backend + frontend finish, before functional QA, and BEFORE the sprint commit lands
- Mandatory output: `docs/sprint-summary/sprint-N-security.md`. What was checked, findings (severity + file:line), what was waived and why. Read-only: reports findings, never applies fixes itself
- Checklist:
  - Clerk JWT verification on every protected route
  - Every DB query scoped to `userId` (no cross-user data leakage)
  - No API keys or tokens in logs or responses
  - Input validated at API boundaries (especially dataset upload, rubric criteria)
  - SQL injection (raw query), XSS (shared links), CSRF, authorization bypass surface checked
  - OpenRouter API key never exposed to the client

**QA Agent** (`qa-agent`)
- Goal format: "Verify [feature] end to end. Test happy path, invalid input, unauthorized user, wrong user's data, empty dataset, large dataset."
- Owns: functional correctness, integration, schema mismatches, error + empty states
- Runs after Security Agent clears, and BEFORE the sprint commit lands
- Test cases required: happy path, invalid input, unauthorized user, wrong user's data, empty data, edge-case data (large dataset, 0-score rubric, 100% pass rate)
- Mandatory output: `docs/sprint-summary/sprint-N-qa.md`. Cases exercised, pass/fail per case, defects found (with repro). Read-only: reports defects, never applies fixes itself

**DevOps Agent** (`devops-agent`)
- Goal format: "Produce the deployment checklist for this sprint."
- Owns: deployment impact, env vars, migrations, Vercel steps, smoke tests, rollback
- Runs after QA clears, before the teaching summary. Skip it for a sprint that adds no env var, no migration, and no job-consumer route change; say so rather than skipping silently
- Mandatory output: what changed, new env vars (name + where + scope), migrations required (yes/no + exact command), numbered deployment steps, rollback plan
- Read-only: writes no application code

**Teaching Agent** (`teaching-agent`)
- Goal format: "After all agents finish, summarize the sprint. Explain it like I'm a CS student who wants to understand it deeply."
- Owns: `docs/sprint-summary/sprint-N.md`, one file per sprint
- Also owns: updating any CLAUDE.md convention the sprint changed. The doc must not drift from the code. Do not add schema, route, or folder listings there
- Waits for: QA Agent sign-off before writing
- Produces, for each sprint:
  - What each file does and why it exists
  - Key technical decisions and why they were made that way
  - Patterns or concepts used (e.g. "this uses the repository pattern because…")
  - What you should be able to explain in an interview about this sprint's work
  - What to look up if you want to go deeper

## Sprint Workflow

Inline by default: one lead session, switching roles in this order and producing every artifact. Role discipline while inline: during the security and QA steps you only *record* findings. The findings file is written before any fix is applied, so the review stays honest.

```
1. Architect role: BEFORE any code
   → write docs/sprint-summary/sprint-N-architect.md: requirements, DB changes,
     full API contract with request/response examples, risks, success criteria
   → this file is the single source of truth for both build steps

2. Backend role   → build to the contract; append any deviations to the
                    architect file (frontend never reads backend code for the API)
3. Frontend role  → build against contract + recorded deviations;
                    loading/error/empty state on every data-fetching component

4. Security role  (adversarial, before the sprint commit)
   → review the sprint diff as an attacker, using the full checklist above
   → write sprint-N-security.md (findings with severity + file:line, concrete
     abuse scenarios) FIRST; end with BLOCK or CLEAR; fixes wait for step 6

5. QA role  (before the sprint commit)
   → happy path, invalid input, unauthorized user, wrong user's data,
     empty + large data; run `npm test` and `npm run test:integration`
   → write sprint-N-qa.md: pass/fail per case, defects with repros;
     end with BLOCK or CLEAR for the commit

6. Fix + commit
   → apply security/QA findings, then land multiple scoped commits
     (feat/fix/test per slice), never one monolith

6b. DevOps role (only if env vars, migrations, or job routes changed)
   → deployment checklist: env vars, migrate deploy, Vercel steps, rollback

7. Teaching role
   → write docs/sprint-summary/sprint-N.md
   → update any CLAUDE.md convention the sprint changed
```

When spawning the agents instead (user asked, or true parallelism pays): the architect file must exist first, and every spawn prompt names that file plus the goal in the role's goal format. Agents start cold; never make one infer the contract from another's code. The agent definitions pin `model: sonnet` so spawns don't burn Opus-rate usage; override per-spawn only when a slice genuinely needs more.
