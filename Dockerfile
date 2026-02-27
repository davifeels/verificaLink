# ── Stage 1: instalar dependências ──────────────────────────────────────────
FROM node:20-alpine AS deps
RUN apk add --no-cache libc6-compat openssl
WORKDIR /app
COPY package.json package-lock.json ./
# Necessário antes do npm ci: o postinstall roda "prisma generate" e precisa do schema
COPY prisma ./prisma
RUN npm ci

# ── Stage 2: build da aplicação ─────────────────────────────────────────────
FROM node:20-alpine AS builder
RUN apk add --no-cache libc6-compat openssl
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
# Gera o Prisma client e faz o build do Next.js
RUN npx prisma generate
RUN npm run build

# ── Stage 3: imagem final de produção ───────────────────────────────────────
FROM node:20-alpine AS runner
RUN apk add --no-cache libc6-compat openssl
WORKDIR /app
ENV NODE_ENV=production

COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/.next ./.next
COPY --from=builder /app/public ./public
COPY --from=builder /app/package.json ./package.json
COPY --from=builder /app/next.config.js ./next.config.js
COPY --from=builder /app/prisma ./prisma

EXPOSE 3000
ENV PORT=3000

# Roda as migrations e inicia o servidor
CMD ["sh", "-c", "npx prisma migrate deploy && npm start"]
