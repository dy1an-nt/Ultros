# Review instructions

Failure in this repo means a user sees another user's prompts or runs, a key leaks, or a score or cost is wrong. Any of these is always Important.

- A claim about behavior needs a file and a line as evidence.
- If a bug is part of a pattern, say so, so every case gets fixed.
- Protected routes go through `withUser`, and ownership through `ctx.db`. A bare `userId:` filter in a route is a bug.
- Public share payloads are built only in `lib/share/resolve.ts`. Check any new field there for private data.
- QStash can deliver a job twice. When a job changes, check that the second delivery is harmless.
- When the model catalog changes, check prices and capability flags against the provider, not memory.
- Skip lockfiles, generated Prisma code, and anything CI already checks.
- Style and naming are a Nit. Report five of those at most.
