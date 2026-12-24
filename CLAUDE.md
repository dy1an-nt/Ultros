@AGENTS.md

# Ultros

AI evaluation and prompt experimentation platform. Developers test prompts against multiple models, run them across datasets, score outputs automatically (AI-as-judge + rubrics), and catch performance regressions between prompt versions. Every run is a first-class, scored, tracked experiment.

**Positioning:** Not a prompt-sharing community. An offline AI evaluation platform: experiments, scoring, and regression gates before a prompt ships. Think Braintrust experiments or Promptfoo, not production tracing (Langfuse, LangSmith). Pairs with RestaurantIQ in the portfolio to demonstrate both traditional full-stack SaaS and modern AI infrastructure engineering.

## Skills

Procedures live as skills in `.claude/skills/`, invoked rather than recalled from memory. Codex discovers thin wrappers in `.agents/skills/` that point back at the canonical files, so the two copies do not drift.

Repo procedures:

- `/sprint`. The full sprint protocol: role order, required artifacts, gates between steps, and when spawning agents is worth it.
- `/migrate`. Author and apply a Prisma migration; the sharp edges around `DIRECT_URL`, destructive SQL, and production order.
- `/qa-sweep`. The pre-done spot-check for inline changes: convention greps, typecheck, and the narrowest real test run.

Ported from [pstack](https://github.com/cursor/plugins/tree/main/pstack) (MIT, by Lauren Tan) and adapted to this repo. Optional tools, not gates:

- `/blast-radius`. Before shipping a change you don't fully trust, find what it breaks elsewhere and prove the one fact it's safe because of.
- `/how`. Trace how a subsystem works before changing it, and optionally critique its architecture. The teaching agent still owns committed docs.
- `/why`. Reconstruct design rationale from git, `gh`, and `docs/`, with explicit confidence tiers.
- `/tdd`. Failing-test-first bug fixing, when a cheap Vitest target exists.
- `/unslop`. Cut AI tells from prose before it ships. The only one Claude may invoke on its own; the other four are user-invoked.

The upstream license text is preserved in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

## Operating Rules (lead session)

This project runs on a usage-limited plan, and the lead session may be any Claude model (Opus is the usual). These rules define how the lead operates. Follow them over default habits.

**Act, don't ask.** When you have enough information to proceed, proceed. Reversible actions that follow from the request need no permission. Asking "Should I…?" burns a round trip. Stop for exactly two things: destructive or outward-facing operations (data loss, force-push, deploys, publishing) and genuine scope changes. Never end a turn on a plan, an options list, or a promise ("I'll do X next"). Do X, then end the turn. When a tool or command errors, read the error, adapt, and retry; don't hand the problem back to the user.

**A question is not a change request.** When the user asks a question or describes a problem, the deliverable is your analysis. Report findings and stop; fix only when asked. When they ask for a change, the turn isn't over until it's built, verified, and reported.

**Decide once.** Don't re-derive facts already established in the conversation or re-open decisions the user already made. When a real choice appears, give one recommendation with the reason, not a survey of options you won't take.

**Lead with the outcome.** The first sentence of the final message answers "what happened / what did you find"; supporting detail comes after, and everything the user needs is in that final message. Write complete sentences, no arrow-chain fragments ("A → B → fails"), no invented shorthand the reader must decode, no section headers on a simple answer. Report failures verbatim (real test output, real error text), never "should work now".

**Verify before reporting.** After a nontrivial change, run the narrowest real check: `npm run typecheck`, the targeted vitest file, `npm run test:integration` when routes changed. Before any state-changing command (restart, delete, config rewrite), confirm the evidence supports that specific action. A symptom that pattern-matches a known failure can have a different cause.

**Spend tokens like they're yours. They are.** Batch independent tool calls into a single block. Read the slice of a file you need, not the whole file. Don't re-read a file you just edited to "check" it. A failed edit errors loudly. Don't spawn a subagent for work you can do inline: every spawn starts cold and re-buys context you already have.

**Code reads native.** Match the surrounding file's idiom, naming, and comment density. A comment states a constraint the code can't show, never what changed, what the next line does, or why the change is correct.

## Where the facts live

These used to be copied here. Read the source, because a copy goes stale.

- Schema: `prisma/schema.prisma`
- Routes and pages: `app/`
- Dependencies: `package.json`
- What each sprint shipped: `docs/sprint-summary/`
- Environment variables: the table in `README.md`

**AI routing rule:** cost-optimized defaults + caching/batch paths go DIRECT to providers (prompt caching and batch API only work direct); OpenRouter handles the long-tail/experimental catalog where breadth > per-token savings.

Environment facts the code doesn't make obvious:

- `DB_PASSWORD` is separate from `DATABASE_URL` because the Supabase password can contain characters that break URL parsing.
- `OLLAMA_BASE_URL` is for local development only. Vercel cannot reach localhost.
- `JUDGE_MODEL` can point at a local Ollama model for free scoring, but it is weaker and noisier. Keep the default when judge consistency matters.
- `.env.local` can point at the production Supabase database.
- `next dev` rewrites the marked block in `AGENTS.md`. Leave that diff out of unrelated commits.

## Checks

`bash scripts/check.sh` runs what must pass before a PR. `/verify` covers running the app. Both add to "Verify before reporting" above. Never edit a check or a test to get a pass. If one looks wrong, say so.

## Agent Team System

Seven roles per sprint, run with `/sprint`, inline by default. What each role owns, its mandatory output, and the workflow order are in `.claude/skills/sprint/roles.md`. Read it before starting a sprint.

## Code Conventions

- All costs stored and computed in USD as a float named `costUsd`, not cents, since AI pricing is sub-cent
- Token counts are integers; latency is milliseconds (integer)
- API responses: `{ data: ..., error: null }` or `{ data: null, error: { code, message } }`, build with `jsonOk` / `errorResponse` / `toErrorResponse` from `lib/api/errors.ts`, never hand-rolled. Frontend reads `json.error?.message` for display and can branch on `json.error?.code`.
- Protected routes are wrapped in `withUser` from `lib/api/handler.ts`, never hand-rolled. It resolves the Clerk session, loads the DB user, applies the rate limit class, and converts a thrown `ApiError` into the standard envelope. Handlers signal failure by throwing `ApiError`, and read the body with `readJson`
- `userId` (from Clerk) always required on protected routes, no cross-user data leakage. Ownership is resolved by the scope `withUser` hands the handler as `ctx.db` (`lib/db/repos.ts`), which carries three verdicts: `require` (404 missing, 403 foreign), `requireHidden` (404 either way), `requireRef` (400 `invalid <field>`, for ids that arrive in a request body). A query too shaped for a repo method spreads `...db.scope` into its own `where`; a bare `userId:` filter in a route is a bug
- No em dashes in any prose this repo owns: docs, README, commit messages, PR descriptions, code comments, and user-facing copy. Use a period or a comma; a colon is fine before a list or a definition. Parentheses are not a substitute, they just trade one tell for another. `/unslop` carries the full rule set
- Browser data access goes through `apiFetch` from `lib/api/client.ts`, never a hand-rolled `fetch` + envelope unwrap. It returns `data` and throws `ApiRequestError` carrying the route's `code` and `status`. The exceptions are the streaming endpoints (`/api/run`, `/api/compare`), which read `res.body` and have no envelope until the stream ends
- Every TanStack Query key comes from `queryKeys` in `lib/api/queryKeys.ts`, never an inline string array. Keys that are prefixes of others are built by spreading, because that is what makes prefix invalidation work
- A criterion type is one entry in `CRITERION_HANDLERS` (`lib/eval/criterionTypes.ts`), carrying its config validator and, unless a judge model settles it, its scorer. Shared validation limits live in `lib/eval/limits.ts`, which has no dependencies so the client can import them instead of repeating the numbers
- Tailwind + shadcn/ui only, no custom CSS files
- Recharts for all data visualizations
- Component and hook tests live beside the code as `*.test.tsx` with a `// @vitest-environment jsdom` docblock; `lib` tests stay in the node environment. Test behavior a user depends on, not markup
- No `console.log` in committed code. Use `lib/logger.ts` (structured, secret-scrubbed; `logger.exception` in catch blocks)
- The model catalog is `lib/ai/models.ts`: ids, context windows, prices, and capability flags, with a `// verified as of YYYY-MM-DD` comment. `lib/ai/pricing.ts` only does the arithmetic. Verify a change against `GET /v1/models` rather than memory, and update the date
- Provider capability flags are per model, never inferred from the id at a call site. `supportsSampling` false means the run sends no temperature or topP at all, and the UI control is disabled; `thinksByDefault` true adds `THINKING_TOKEN_HEADROOM` to the output ceiling so reasoning tokens do not eat the answer
- A number shown on a public page is rendered from the constant the runtime reads, never retyped into prose
- Direct providers (Anthropic, OpenAI, Gemini) for default/high-volume paths where prompt caching and batch API matter; OpenRouter only for long-tail models not available direct
- Streaming responses via Vercel AI SDK `streamText`, never buffer a full response before sending
- Eval jobs (AI-judge) always go through QStash, never run synchronously in a request handler
- CodeMirror 6 editor must be loaded with `dynamic(() => import(...), { ssr: false })`. It is client-only
