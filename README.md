# kan-railway

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/kan-or-just-updated-trello-alternative-y?referralCode=Z1xivh&utm_medium=integration&utm_source=template&utm_campaign=generic)

**Deploy on Railway:** [Kan template](https://railway.com/deploy/kan-or-just-updated-trello-alternative-y?referralCode=Z1xivh&utm_medium=integration&utm_source=template&utm_campaign=generic)

Wrapper image over [Kan](https://github.com/kanbn/kan) for Railway, built for the
`Kan | (Just Updated) Open Source Trello Alternative, Self-Hosted Kanban Board` template.

Both upstream images follow their rolling `0.8` line (Kan is 0.x, so the minor is its
breaking line), and CI rebuilds this image every Monday with `pull: true`, so the newest
0.8.x arrives without an edit here. The image is published as `ghcr.io/bon5co/kan-railway:0.8`
(and `:latest`), never as an exact version.

- `ghcr.io/kanbn/kan:0.8` — the all-in-one Kan image: the Next.js web app plus the embedded
  REST API (distroless).
- `ghcr.io/kanbn/kan-migrate:0.8` — the drizzle migrations (files only; the drizzle-kit
  toolchain is reinstalled here on `node:24-trixie-slim`, the Node major and Debian release
  upstream ships Kan on).

## What this changes

1. **Migrations run in the app container, before the server starts.** Upstream
   models the migration as a separate run-once container. Railway starts every
   service in a project concurrently, so a template that keeps them separate
   races its own schema on first boot and leaves a finished job container in the
   project forever.
2. **Public URLs are derived from `RAILWAY_PUBLIC_DOMAIN` at run time.** Without
   them Better Auth signs cookies for `localhost` and invite links are dead.
   Explicitly-set values win, so a custom domain still works.
3. **`drizzle.config.ts` no longer forces TLS.** Upstream hardcodes
   `ssl: NODE_ENV === "production"`, which cannot connect to a plain Postgres on
   Railway's project-private network. Set `POSTGRES_SSL=true` to restore it.
4. **The template's literal settings are baked in.** `NEXT_PUBLIC_ALLOW_CREDENTIALS=true`,
   `NEXT_PUBLIC_DISABLE_EMAIL=true` and `KAN_EMBEDDED_API=/app/api/main.mjs` (upstream's
   all-in-one image sets that last one in its own `ENV`, which a `COPY` of `/app` does not
   carry over) are image defaults, so the Railway deploy form has nothing to fill in.
5. **Two silent-data-loss modes became refusals.** Empty `POSTGRES_URL` (Kan
   falls back to ephemeral in-container PGLite) and empty `BETTER_AUTH_SECRET`
   (forgeable sessions) both exit with a named error instead of booting.

## What it does not change

Sign-up stays open, as upstream ships it: with no SMTP configured there is no invite flow, so
closing it before the first account exists would lock the deployer out. Set
`NEXT_PUBLIC_DISABLE_SIGN_UP=true` once your account exists. Kan registers social providers
only for a non-empty `*_CLIENT_ID`/`*_CLIENT_SECRET` pair
([`packages/auth/src/auth.ts`](https://github.com/kanbn/kan/blob/main/packages/auth/src/auth.ts)).
