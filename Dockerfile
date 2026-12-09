# Wrapper over Kan's official images, both on their rolling 0.8 line.
#
# Kan is 0.x, so the minor is its breaking line: `0.8` rolls to the newest 0.8.x
# and never to 0.9. CI rebuilds this image weekly with `pull: true`, which
# re-resolves both upstream tags, so patch releases arrive without an edit here.
#
# Upstream ships Kan as the all-in-one `kan` image (Next.js web app plus the
# embedded REST API, distroless, no shell) and `kan-migrate` (a run-once
# drizzle-kit container). On Railway a run-once container is a poor fit --
# services start concurrently, so the web app races the migration on first
# boot, and the migrate service then sits in the deployer's project forever
# with nothing to do.
#
# This image runs the migration inside the web container's own entrypoint,
# before the server starts, and derives every URL Kan needs from
# RAILWAY_PUBLIC_DOMAIN so nothing points at localhost.

# --- migration tooling, built against glibc to match the web image ----------
# Node 24 is the runtime major upstream builds and ships Kan on
# (apps/web/Dockerfile: ARG NODE_VERSION=24, distroless nodejs24-debian13).
FROM node:24-trixie-slim AS migrate

WORKDIR /db

COPY --from=ghcr.io/kanbn/kan-migrate:0.8 /db/migrations ./migrations

# Upstream's drizzle.config.ts hardcodes `ssl: NODE_ENV === "production"`, which
# fails against a plain Postgres on Railway's private network. Traffic between
# services never leaves the project, so SSL is not required here.
COPY drizzle.config.ts ./drizzle.config.ts

RUN npm init -y >/dev/null && \
    npm install --save-exact --no-audit --no-fund \
      drizzle-kit@0.30.6 drizzle-orm@0.41.0 pg@8.14.1 && \
    npm cache clean --force

# --- runtime ---------------------------------------------------------------
FROM node:24-trixie-slim

WORKDIR /app

COPY --from=ghcr.io/kanbn/kan:0.8 /app /app
COPY --from=migrate /db /db

COPY railway-entrypoint.sh /usr/local/bin/railway-entrypoint.sh
RUN chmod +x /usr/local/bin/railway-entrypoint.sh && \
    chown -R 1000:1000 /app /db

# The literals that used to be template variables are baked here: templateGenerate
# publishes a literal variable as a required blank, and the deploy form must be
# submittable empty. Email/password sign-in is off in Kan unless
# NEXT_PUBLIC_ALLOW_CREDENTIALS=true; NEXT_PUBLIC_DISABLE_EMAIL hides the invite
# and password-reset flows that need SMTP, which this template does not configure.
# KAN_EMBEDDED_API is the upstream all-in-one image's ENV, which a COPY of /app
# does not carry over: bootstrap.cjs starts the bundled REST API when it is set.
ENV NODE_ENV=production \
    HOSTNAME=0.0.0.0 \
    PORT=3000 \
    KAN_EMBEDDED_API=/app/api/main.mjs \
    NEXT_PUBLIC_ALLOW_CREDENTIALS=true \
    NEXT_PUBLIC_DISABLE_EMAIL=true

USER 1000:1000

EXPOSE 3000
ENTRYPOINT ["/usr/local/bin/railway-entrypoint.sh"]
