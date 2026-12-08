#!/bin/bash
set -euo pipefail

if (( EUID == 0 )); then
    printf 'Launch the provided app as agent-admin over SSH.\n' >&2
    exit 1
fi

source /etc/agent-app.env
export AGENT_HOME AGENT_PORT AGENT_UPLOAD_DIR AGENT_KEY_PATH AGENT_LOG_DIR
umask 007
# The provided binary expects its key directory and opens the secret.key alias.
# Keep the full path in the mission config and adapt it only here at launch.
[[ $AGENT_KEY_PATH == "$AGENT_HOME/api_keys/t_secret.key" && -r $AGENT_KEY_PATH ]] || {
    printf 'The configured key file must be readable at %s/api_keys/t_secret.key\n' "$AGENT_HOME" >&2
    exit 1
}
AGENT_KEY_PATH=${AGENT_KEY_PATH%/*}
[[ $AGENT_KEY_PATH/secret.key -ef $AGENT_KEY_PATH/t_secret.key ]] || {
    printf 'Create a relative alias secret.key -> t_secret.key in %s\n' "$AGENT_KEY_PATH" >&2
    exit 1
}
exec "$AGENT_APP_BINARY"
