# CAHN website and CMS, earlier build

**Not live.** This Payload CMS version was never published. CAHN's current website is a different project, `cahn-redesign` on Vercel. Read `AGENTS.md` too: it holds the framework's own notes.

- **Commands:** `npm run dev`, `npm run typecheck`, `npm run build`. Setup is in `README.md`
- **Stack:** Next.js 16, Payload CMS 3, Supabase Postgres, Stripe and Paystack
- **Access rules:** `src/access`. **Content types:** `src/collections` and `src/globals`
- Schema changes go through `npm run payload migrate:create`, never by hand

## Branches

| Branch | Holds |
| --- | --- |
| `main` | First build. Its `vercel.json` asks for a job every 5 minutes, which Vercel's free plan refuses |
| `feature/website-cms-rebuild` | Five fixes that never reached `main`: daily job, Node 22, Supabase sign-in, migration and address fixes |
| `feature/crm-backend`, `feature/crm-backend-v2` | Customer records work. Only v2 built successfully |

If this project is picked up again, start from `feature/website-cms-rebuild`.

## Known weaknesses in packages

Compatible updates are in. The rest need newer major versions of `sharp`, `happy-dom` and Payload's own tools, and testing against a real database, so do them before this is ever published.

## Change log

- **24 December 2026:** compatible security updates, status notes, licence notice, this file
