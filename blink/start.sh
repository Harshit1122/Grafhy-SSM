#!/blink/busybox sh
# Written by Blink. Starts everything this app needs in one container. The app
# itself is what follows this script in the Dockerfile's CMD.
#
# When the app ends, the container ends, and Docker starts it again.
# A worker that ends is started again by itself.

main=$$
app_ended() { kill -USR1 $main; }
# Everyone gets the signal, and then the time to finish what they do
stop() { trap "" TERM INT USR1; kill -TERM -1 2>/dev/null; wait; exit "$1"; }
trap "stop 0" TERM INT
trap "stop 1" USR1

app_answers() { /blink/busybox nc -z 127.0.0.1 8000 >/dev/null 2>&1; }
wait_for_app() { tries=0; until app_answers || [ $tries -ge "$1" ]; do tries=$((tries + 1)); /blink/busybox sleep 1; done; }

# The login that the server made up for the file storage. A storage elsewhere keeps the login from the settings.
unset BLINK_FILES_KEY BLINK_FILES_SECRET

# The web server has the public port, and the app one of its own
export BLINK_PORT="${PORT:-8080}"
export PORT=8000

( trap : TERM; "$@"; app_ended ) &

# Only when the app answers, so that nobody sees a website without it
( trap "exit 0" TERM; until app_answers; do /blink/busybox sleep 1; done
  trap : TERM; PORT=$BLINK_PORT XDG_DATA_HOME=/tmp XDG_CONFIG_HOME=/tmp /blink/caddy run --config /blink/Caddyfile --adapter caddyfile; app_ended ) &

wait
exit 1
