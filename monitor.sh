#!/bin/bash
set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
umask 007

fail() {
    printf '[FAIL] %s\n' "$*" >&2
    exit 1
}

if (( EUID == 0 )); then
    fail 'Run as the same non-root account that runs the app (agent-admin).'
fi
source /etc/agent-app.env

printf '====== SYSTEM MONITOR RESULT ======\n\n[HEALTH CHECK]\n'
[[ -x $AGENT_APP_BINARY ]] || fail "App executable is missing: $AGENT_APP_BINARY"
account_pids=$(ps -u "$EUID" -o pid=) || fail 'Cannot query the application account processes.'
app_pids=()
while read -r pid; do
    if [[ -n $pid && /proc/$pid/exe -ef $AGENT_APP_BINARY ]]; then
        app_pids+=("$pid")
    fi
done <<< "$account_pids"

(( ${#app_pids[@]} > 0 )) || fail "Process is not running: ${AGENT_APP_BINARY##*/}"
printf 'Process %s [OK] (candidate PIDs: %s)\n' "${AGENT_APP_BINARY##*/}" "${app_pids[*]}"

listeners=$(ss -H -ltnp "sport = :$AGENT_PORT") || fail 'Cannot read TCP listeners.'
listener_pid=
for pid in "${app_pids[@]}"; do
    if [[ $listeners == *"pid=$pid,"* ]]; then
        listener_pid=$pid
        break
    fi
done
[[ -n $listener_pid ]] || fail "No TCP $AGENT_PORT listener owned by the app."
printf 'TCP %s LISTEN [OK] (PID: %s)\n' "$AGENT_PORT" "$listener_pid"

if firewall_status=$(sudo -n /usr/sbin/ufw status 2>&1); then
    case ${firewall_status%%$'\n'*} in
        'Status: active') printf 'UFW [OK] (active)\n' ;;
        'Status: inactive') printf '[WARNING] UFW is inactive.\n' ;;
        *) printf '[WARNING] Unexpected UFW status output.\n' ;;
    esac
else
    printf '[WARNING] Could not verify UFW status: %s\n' "${firewall_status%%$'\n'*}"
fi

# /proc/stat guest fields are already included in user/nice.
cpu_totals() {
    local label user nice system idle iowait irq softirq steal rest
    read -r label user nice system idle iowait irq softirq steal rest < /proc/stat
    [[ $label == cpu ]] || return 1
    printf '%s %s\n' \
        "$(( user + nice + system + idle + iowait + irq + softirq + steal ))" \
        "$(( idle + iowait ))"
}

before=$(cpu_totals) || fail 'Cannot read the first CPU counter sample.'
sleep 1
after=$(cpu_totals) || fail 'Cannot read the second CPU counter sample.'
read -r total_before idle_before <<< "$before"
read -r total_after idle_after <<< "$after"
total_delta=$(( total_after - total_before ))
idle_delta=$(( idle_after - idle_before ))
(( total_delta > 0 && idle_delta >= 0 && idle_delta <= total_delta )) ||
    fail 'CPU counters do not form a valid sample.'
cpu=$(awk -v total="$total_delta" -v idle="$idle_delta" 'BEGIN { printf "%.1f", 100 * (total-idle)/total }')

mem=$(awk '
    $1 == "MemTotal:" { total = $2 }
    $1 == "MemAvailable:" { available = $2; found = 1 }
    END {
        if (!found || total <= 0 || available > total) exit 1
        printf "%.1f", 100 * (total-available)/total
    }
' /proc/meminfo) || fail 'Cannot read valid MemTotal/MemAvailable counters.'

disk=$(df -P -- / | awk 'NR == 2 { print $5 }') || fail 'Cannot read root filesystem usage.'
[[ $disk =~ ^[0-9]+%$ ]] || fail 'Root filesystem usage is not a percentage.'
disk=${disk%\%}

printf '\n[RESOURCE MONITORING]\nCPU Usage : %s%%\nMEM Usage : %s%%\nDISK Used  : %s%%\n' "$cpu" "$mem" "$disk"
awk -v cpu="$cpu" -v mem="$mem" -v disk="$disk" '
    function warn(label, value, limit) {
        if (value + 0 > limit) printf "[WARNING] %s threshold exceeded (%s%% > %s%%)\n", label, value, limit
    }
    BEGIN { warn("CPU", cpu, 20); warn("MEM", mem, 10); warn("DISK_USED", disk, 80) }
'

log_file="$AGENT_LOG_DIR/monitor.log"
exec 9>>"$AGENT_LOG_DIR/.monitor.lock"
flock -x -w 10 9 || fail 'Timed out waiting for the monitor log lock.'
printf -v record '[%s] PID:%s CPU:%s%% MEM:%s%% DISK_USED:%s%%' \
    "$(date '+%Y-%m-%d %H:%M:%S')" "$listener_pid" "$cpu" "$mem" "$disk"
max_bytes=$((10 * 1024 * 1024))
if [[ -f $log_file ]]; then
    log_bytes=$(stat -c %s -- "$log_file") || fail 'Cannot measure monitor.log.'
    if (( log_bytes + ${#record} + 1 > max_bytes )); then
        # Keep the active file and nine rotated files. All names match *.log.
        rm -f -- "$AGENT_LOG_DIR/monitor.9.log"
        for ((index = 8; index >= 1; index--)); do
            old="$AGENT_LOG_DIR/monitor.$index.log"
            if [[ -f $old ]]; then
                mv -T -- "$old" "$AGENT_LOG_DIR/monitor.$((index + 1)).log"
            fi
        done
        mv -T -- "$log_file" "$AGENT_LOG_DIR/monitor.1.log"
    fi
fi
printf '%s\n' "$record" >> "$log_file"
printf '\n[INFO] Log appended: %s\n' "$log_file"
