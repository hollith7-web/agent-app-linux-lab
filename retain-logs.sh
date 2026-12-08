#!/bin/bash
set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
umask 007
shopt -s nullglob
source /etc/agent-app.env

archive_dir=/var/log/monitor/agent-app/archive
for dir in "$AGENT_LOG_DIR" "$archive_dir"; do
    if [[ ! -d $dir || ! -r $dir || ! -w $dir || ! -x $dir ]]; then
        printf '[WARNING] Missing or inaccessible directory: %s\n' "$dir" >&2
        exit 1
    fi
done

temp=
trap 'if [[ -n $temp ]]; then rm -f -- "$temp"; fi' EXIT
trap 'exit 1' HUP INT TERM
exec 9>>"$AGENT_LOG_DIR/.monitor.lock"
flock -x -w 10 9 || { printf '[WARNING] Log lock is busy.\n' >&2; exit 1; }

now=$(date +%s)
compress_before=$(( now - 7 * 24 * 60 * 60 ))
delete_before=$(( now - 30 * 24 * 60 * 60 ))
compressed=0
deleted=0
failed=0

for file in "$AGENT_LOG_DIR"/*.log; do
    [[ -f $file && ! -L $file ]] || continue
    if ! mtime=$(stat -c %Y -- "$file"); then
        failed=1
        continue
    fi
    (( mtime <= compress_before )) || continue

    temp=$(mktemp -- "$archive_dir/.pending.XXXXXXXXXX")
    dest="$archive_dir/${file##*/}.$now.${temp##*.}.gz"
    # Publish a complete gzip before dropping the source and retain the new archive's mtime.
    if gzip -c -- "$file" > "$temp" && gzip -t -- "$temp" &&
        chmod 0660 "$temp" && ln -T -- "$temp" "$dest" && rm -- "$file"; then
        printf '[INFO] Archived: %s\n' "${dest##*/}"
        compressed=$((compressed + 1))
    else
        printf '[WARNING] Could not archive: %s\n' "$file" >&2
        failed=1
    fi
    rm -f -- "$temp"
    temp=
done

for file in "$archive_dir"/*.gz; do
    [[ -f $file && ! -L $file ]] || continue
    if ! mtime=$(stat -c %Y -- "$file"); then
        failed=1
        continue
    fi
    (( mtime <= delete_before )) || continue
    if rm -- "$file"; then
        printf '[INFO] Deleted expired archive: %s\n' "${file##*/}"
        deleted=$((deleted + 1))
    else
        printf '[WARNING] Could not delete: %s\n' "$file" >&2
        failed=1
    fi
done

printf '[INFO] Compressed: %d, deleted: %d\n' "$compressed" "$deleted"
exit "$failed"
