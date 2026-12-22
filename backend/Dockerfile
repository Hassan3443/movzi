# MOVZI backend + web demo. One process serves the API and the demo app.
FROM node:22-slim AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY tsconfig.json ./
COPY src ./src
RUN npm run build && npm prune --omit=dev

FROM node:22-slim
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY --from=build /app/package.json ./package.json
COPY public ./public
# The demo needs MOVZI_DEMO=1 for the one-tap sign-in (POST /demo/session), and it must
# never carry MOVZI_DEV=1: that flag echoes OTP codes to anyone who asks, and this image
# is what a deployed instance runs. Only a fresh demo database is seeded on boot.
ENV MOVZI_DEMO=1 \
    MOVZI_DEV=0 \
    MOVZI_DB=/data/movzi.db \
    MOVZI_UPLOADS=/data/uploads \
    PORT=4000
RUN mkdir -p /data && chown -R node:node /data
USER node
EXPOSE 4000
CMD ["sh", "-c", "node dist/seed/run.js --if-empty && node dist/server.js"]
