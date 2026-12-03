# syntax=docker/dockerfile:1
ARG ALPINE_VERSION=3.23

FROM node:24-alpine${ALPINE_VERSION} AS client-build
WORKDIR /usr/src/app/client
COPY client/package.json client/package-lock.json ./
RUN npm ci --include=dev
COPY --exclude=node_modules client/ ./
RUN npm run build

FROM node:24-alpine${ALPINE_VERSION} AS server-deps
WORKDIR /usr/src/app/server
COPY server/package.json server/package-lock.json ./
RUN npm ci --omit=dev

FROM alpine:${ALPINE_VERSION} AS runtime
ENV NODE_ENV=production
WORKDIR /usr/src/app/server
RUN apk --no-cache upgrade \
    && apk add --no-cache ca-certificates libstdc++ libatomic \
    && addgroup -S appgroup \
    && adduser -S -G appgroup appuser \
    && chown appuser:appgroup /usr/src/app /usr/src/app/server

COPY --from=server-deps /usr/local/bin/node /usr/local/bin/node
COPY --from=server-deps /usr/local/bin/docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN node --version
COPY --chown=appuser:appgroup --exclude=node_modules --exclude=.env --exclude=.env.* --exclude=.npmrc server/ ./
COPY --chown=appuser:appgroup --from=server-deps /usr/src/app/server/node_modules/ ./node_modules/
COPY --chown=appuser:appgroup --from=client-build /usr/src/app/client/public/ ./public/

USER appuser
EXPOSE 5000
ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["node", "server.js"]
