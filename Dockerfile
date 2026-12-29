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
# Startup supervisor (deployment wrapper only; bot.js is untouched).
# If Telegram reports a 409 polling conflict, restart the whole node process so a clean single poller takes over
# instead of the in-process restart loop spinning forever.
RUN printf '%s\n' \
'#!/bin/sh' \
'export TELEGRAM_BOT_TOKEN="${TELEGRAM_BOT_TOKEN:-$BOT_TOKEN}"' \
'n=0' \
'while true; do' \
'  n=$((n+1))' \
'  LOG="/tmp/bot-$n.log"' \
'  node /app/bot.js > "$LOG" 2>&1 &' \
'  pid=$!' \
'  tail -f "$LOG" 2>/dev/null &' \
'  tpid=$!' \
'  while kill -0 "$pid" 2>/dev/null; do' \
'    sleep 1' \
'    if grep -q "409 Conflict" "$LOG" 2>/dev/null; then' \
'      echo "Polling conflict detected - restarting clean bot process" >&2' \
'      kill -9 "$pid" 2>/dev/null' \
'      break' \
'    fi' \
'  done' \
'  kill "$tpid" 2>/dev/null' \
'  wait "$pid" 2>/dev/null' \
'  sleep 3' \
'done' > /app/start.sh && chmod 755 /app/start.sh
RUN mkdir -p /app /home/appjet && chown -R 10001:10001 /app /home/appjet
ENV HOME=/home/appjet
USER 10001:10001
CMD ["sh","/app/start.sh"]
