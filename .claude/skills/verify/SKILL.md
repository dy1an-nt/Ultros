---
name: verify
description: Check an Ultros change by running it the way someone would use it, with test data only. Use after scripts/check.sh passes and before calling a change to routes, lib, or pages done.
---

# Verify by running it

First run `bash scripts/check.sh`. It includes the integration suite, which runs the real route handlers against a local Postgres. That is the main proof for anything behind sign-in. The suite truncates every table and refuses any host but localhost.

Prisma downloads its engine from `binaries.prisma.sh`. In a cloud environment, add that host to the allowed domains, or `prisma generate` and the integration tests fail with a 403.

Never use the real `.env.local` here. It can point at the production Supabase database.

## Start the app with placeholder keys

```bash
NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY=pk_test_ZXhhbXBsZS5jbGVyay5hY2NvdW50cy5kZXYk \
CLERK_SECRET_KEY=sk_test_placeholder \
DATABASE_URL=postgresql://postgres@localhost:5432/ultros_test \
DIRECT_URL=postgresql://postgres@localhost:5432/ultros_test \
DB_PASSWORD=postgres NEXT_PUBLIC_APP_URL=http://localhost:3100 \
PORT=3100 npm run dev
```

## Exercise the change

1. `/` and `/docs` return 200 without an account. Take a screenshot of any public page you changed.
2. `/dashboard` and any protected `/api` route redirect when signed out. A 200 there is a security bug.
3. For a protected route, run its spec: `npm run test:integration -- <pattern>`. Cover a signed-out caller and another user's id, not only the happy path.

## What this cannot prove

Placeholder Clerk keys cannot sign anyone in, so signed-in pages are not covered. Do not make real model calls from here. When the change depends on either, say so in the summary and name the check still needed.

`next dev` rewrites the marked block in `AGENTS.md`. Leave that diff out of your commit.

Report the commands you ran and their output. Stop the server when you finish.
