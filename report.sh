#!/bin/bash
set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
umask 007
source /etc/agent-app.env

start=
end=
if (( $# != 0 && $# != 2 )); then
    printf 'Usage: %s ["YYYY-MM-DD HH:MM:SS" "YYYY-MM-DD HH:MM:SS"]\n' "$0" >&2
    exit 2
fi
if (( $# == 2 )); then
    for input in "$@"; do
        if [[ ! $input =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}\ [0-9]{2}:[0-9]{2}:[0-9]{2}$ ]] ||
            ! normalized=$(date -d "$input" '+%F %T' 2>/dev/null) || [[ $normalized != "$input" ]]; then
            printf '[ERROR] Invalid timestamp: %s\n' "$input" >&2
            exit 2
        fi
    done
    start=$1
    end=$2
    if [[ $start > $end ]]; then
        printf '[ERROR] Start time is after end time.\n' >&2
        exit 2
    fi
fi

exec 9>>"$AGENT_LOG_DIR/.monitor.lock"
flock -s -w 10 9 || { printf '[ERROR] Log lock is busy.\n' >&2; exit 1; }
log_file="$AGENT_LOG_DIR/monitor.log"
if [[ ! -e $log_file ]]; then
    printf '[INFO] monitor.log does not exist yet.\nSamples: 0\n'
    exit 0
fi

awk -v start="$start" -v end="$end" '
    function record_metric(name, value, stamp) {
        sum[name] += value
        if (samples == 1 || value > max[name]) { max[name] = value; max_at[name] = stamp }
        if (samples == 1 || value < min[name]) { min[name] = value; min_at[name] = stamp }
    }
    function print_metric(name) {
        printf "[%s]\nAverage : %.2f%%\nMaximum : %.2f%% at %s\nMinimum : %.2f%% at %s\n",
            name, sum[name]/samples, max[name], max_at[name], min[name], min_at[name]
    }
    NF != 6 ||
        $1 !~ /^\[[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ ||
        $2 !~ /^[0-9][0-9]:[0-9][0-9]:[0-9][0-9]\]$/ ||
        $3 !~ /^PID:[0-9]+$/ || $4 !~ /^CPU:[0-9]+(\.[0-9]+)?%$/ ||
        $5 !~ /^MEM:[0-9]+(\.[0-9]+)?%$/ || $6 !~ /^DISK_USED:[0-9]+%$/ { malformed++; next }
    {
        stamp = substr($1, 2) " " substr($2, 1, 8)
        if ((start != "" && stamp < start) || (end != "" && stamp > end)) next
        samples++
        record_metric("CPU", substr($4, 5) + 0, stamp)
        record_metric("MEM", substr($5, 5) + 0, stamp)
        record_metric("DISK_USED", substr($6, 11) + 0, stamp)
    }
    END {
        print "====== STATISTICS REPORT ======"
        if (samples) {
            print_metric("CPU")
            print_metric("MEM")
            print_metric("DISK_USED")
        }
        printf "Samples: %d\n", samples
        if (malformed) printf "[WARNING] Skipped malformed records: %d\n", malformed > "/dev/stderr"
    }
' "$log_file"
