# syntax=docker/dockerfile:1
# Debian, not Alpine: sqlite-vec ships prebuilt glibc extensions.
FROM node:24-bookworm-slim AS build
WORKDIR /app
# The repo pins npm 12, which no Node image bundles yet; an older npm stops with EBADDEVENGINES.
RUN npm install -g npm@12.2.3
COPY package.json package-lock.json ./
RUN npm ci --ignore-scripts
COPY tsconfig.json tsconfig.build.json ./
COPY src ./src
RUN npm run build

FROM node:24-bookworm-slim
WORKDIR /app
ENV NODE_ENV=production \
    BRAIN_DATA_DIR=/data \
    BRAIN_HOST=0.0.0.0 \
    BRAIN_PORT=8270
RUN npm install -g npm@12.2.3 && npm cache clean --force
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts && npm cache clean --force
COPY --from=build /app/dist ./dist
COPY LICENSE ./
RUN mkdir -p /data && chown node:node /data
USER node
VOLUME ["/data"]
EXPOSE 8270
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD ["node", "-e", "fetch('http://127.0.0.1:' + (process.env.BRAIN_PORT || 8270) + '/healthz').then((r) => process.exit(r.ok ? 0 : 1), () => process.exit(1))"]
ENTRYPOINT ["node", "dist/cli.js"]
CMD ["serve"]
