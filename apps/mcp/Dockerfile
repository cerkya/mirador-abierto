FROM node:26-alpine AS base
ENV PNPM_HOME=/pnpm PATH=/pnpm:$PATH
RUN npm install -g corepack@0.36.0 && corepack enable
WORKDIR /app

FROM base AS deps
COPY pnpm-workspace.yaml pnpm-lock.yaml package.json ./
COPY apps/mcp/package.json apps/mcp/package.json
RUN node -e "const fs=require('node:fs');const p=JSON.parse(fs.readFileSync('package.json'));delete p.scripts.prepare;fs.writeFileSync('package.json',JSON.stringify(p))"
RUN --mount=type=cache,id=pnpm,target=/pnpm/store \
    pnpm install --frozen-lockfile --prod --filter @mirador/mcp...

FROM base AS runner
ARG APP_VERSION=
ENV APP_VERSION=$APP_VERSION
ENV NODE_ENV=production PORT=3000 MIRADOR_API_URL=https://api-mirador.cerkya.com
COPY --from=deps /app/node_modules ./node_modules
COPY --from=deps /app/apps/mcp/node_modules ./apps/mcp/node_modules
COPY pnpm-workspace.yaml package.json ./
COPY apps/mcp/package.json ./apps/mcp/package.json
COPY apps/mcp/src ./apps/mcp/src
WORKDIR /app/apps/mcp
USER node
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s CMD wget -qO- http://127.0.0.1:3000/healthz || exit 1
CMD ["node", "--import", "tsx/esm", "src/index.ts"]
