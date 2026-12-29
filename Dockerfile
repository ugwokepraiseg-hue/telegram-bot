FROM node:26-alpine
# The date keys the build cache so this layer installs today's OS fixes; AppJet keeps it current on deploy.
RUN echo "os-refresh 2026-12-29" && apk upgrade --no-cache
WORKDIR /app
COPY artifacts/telegram-bot/package.json ./package.json
# Override transitive vulnerable versions pulled in by node-telegram-bot-api; no bot code changes.
RUN npm pkg set 'overrides.form-data=2.5.6' 'overrides.uuid=11.1.1'
RUN npm install --omit=dev express@^5.2.1
COPY artifacts/telegram-bot/src/bot.js ./bot.js
ENV NODE_ENV=production
ENV PORT=3000
EXPOSE 3000
RUN mkdir -p /app /home/appjet && chown -R 10001:10001 /app /home/appjet
ENV HOME=/home/appjet
USER 10001:10001
CMD ["sh","-c","exec env TELEGRAM_BOT_TOKEN=\"${TELEGRAM_BOT_TOKEN:-$BOT_TOKEN}\" node bot.js"]
