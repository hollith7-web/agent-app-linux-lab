#!/bin/bash
set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
source /etc/agent-app.env

if [[ $(id -un) != agent-admin ]]; then
    printf 'Register this crontab over SSH as agent-admin.\n' >&2
    exit 1
fi
for script in monitor.sh retain-logs.sh; do
    [[ -s $AGENT_HOME/bin/$script && -x $AGENT_HOME/bin/$script ]] ||
        { printf 'Missing installed script: %s\n' "$script" >&2; exit 1; }
done

previous=$(mktemp)
updated=$(mktemp)
trap 'rm -f -- "$previous" "$updated"' EXIT
if ! crontab -l >"$previous" 2>"$updated"; then
    if ! grep -qx 'no crontab for agent-admin' "$updated"; then
        cat "$updated" >&2
        exit 1
    fi
fi

awk '
    /^# BEGIN agent-app tasks$/ { managed = 1; next }
    /^# END agent-app tasks$/ { managed = 0; next }
    !managed { print }
    END { if (managed) exit 1 }
' "$previous" > "$updated"
cat >> "$updated" <<EOF
# BEGIN agent-app tasks
* * * * * /bin/bash -o pipefail -c '$AGENT_HOME/bin/monitor.sh 2>&1 | /usr/bin/logger -t agent-app-monitor'
17 3 * * * /bin/bash -o pipefail -c '$AGENT_HOME/bin/retain-logs.sh 2>&1 | /usr/bin/logger -t agent-app-retention'
# END agent-app tasks
EOF
crontab "$updated"
crontab -l
