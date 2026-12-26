#!/bin/bash
set -euo pipefail

# Back up a directory into an existing borg repository.
#
# Usage: ./borg_backup.sh [-r repo] [-p prefix] [-H hook] [-k] [-c] [-V] [directory]
#   directory  what to back up; if omitted, a menu is shown (pratiche,
#              pratiche.git, Darktable, or a path typed by hand)
#   -r repo    borg repository (default: $BORG_REPO)
#   -p prefix  archive name prefix (default: basename of directory)
#   -H hook    command to run before the backup (e.g. a db dump or snapshot
#              script); the backup is aborted if it fails
#   -k         prune old archives (7 daily, 4 weekly, 6 monthly), then compact
#   -c         check repository consistency after the backup
#   -V         with -c, also verify data (slow, reads every chunk)
#
# While it runs, the computer is kept from idling or suspending (systemd-inhibit).
# Set BORG_BACKUP_INHIBITED=1 to skip this.
#
# Passphrase: export BORG_PASSPHRASE or BORG_PASSCOMMAND, or you will be prompted.
# Archives are named <prefix>-YYYY-MM-DD_HH:MM:SS

# Re-run under systemd-inhibit so the machine doesn't suspend mid-backup
if [ -z "${BORG_BACKUP_INHIBITED:-}" ] && command -v systemd-inhibit &> /dev/null; then
    export BORG_BACKUP_INHIBITED=1
    exec systemd-inhibit --what=idle:sleep --who=borg_backup \
        --why="Borg backup running" "$0" "$@"
fi

REPO="${BORG_REPO:-}"
PREFIX=""
HOOK=""
PRUNE=0
CHECK=0
VERIFY=0

usage() { sed -n '/^# Back up/,/^$/p' "$0"; }

while getopts "r:p:H:kcVh" opt; do
    case $opt in
        r) REPO="$OPTARG" ;;
        p) PREFIX="$OPTARG" ;;
        H) HOOK="$OPTARG" ;;
        k) PRUNE=1 ;;
        c) CHECK=1 ;;
        V) VERIFY=1 ;;
        *) usage; exit 1 ;;
    esac
done
shift $((OPTIND - 1))

if ! command -v borg &> /dev/null; then
    echo "Error: borg not installed."
    exit 1
fi

SRCS=()

menu() {
    if [ ! -t 0 ]; then
        echo "Error: no directory given and no terminal for the menu."
        usage
        exit 1
    fi
    echo "What do you want to back up?"
    echo "  1) pratiche      (~/Documents/pratiche)"
    echo "  2) pratiche.git  (~/Documents/pratiche.git)"
    echo "  3) Darktable     (~/Pictures/Darktable + ~/.config/darktable)"
    echo "  4) Other         (type a path)"
    echo "  q) Quit"
    local choice
    read -rp "Choice: " choice
    case "$choice" in
        1) SRCS=("$HOME/Documents/pratiche")
           REPO="${REPO:-/media/carlo/Backup_doc/borg}" ;;
        2) SRCS=("$HOME/Documents/pratiche.git")
           REPO="${REPO:-/media/carlo/Backup_doc/borg}" ;;
        3) SRCS=("$HOME/Pictures/Darktable" "$HOME/.config/darktable")
           PREFIX="${PREFIX:-photos}"
           if [ -z "$REPO" ]; then
               echo "Where to?"
               echo "  1) NUC            (ssh://carlo@office-nuc/./borg-photos)"
               echo "  2) Portable drive (/media/carlo/Backup_doc/borg-photos)"
               local dest
               read -rp "Choice: " dest
               case "$dest" in
                   1) REPO="ssh://carlo@office-nuc/./borg-photos" ;;
                   2) REPO="/media/carlo/Backup_doc/borg-photos" ;;
                   *) echo "Invalid choice."; exit 1 ;;
               esac
           fi
           echo "Remember to close Darktable first." ;;
        4) local path
           read -rp "Path to back up: " path
           SRCS=("${path/#\~/$HOME}")
           if [ -z "$REPO" ]; then
               read -rp "Repository: " REPO
           fi ;;
        q|Q) exit 0 ;;
        *) echo "Invalid choice."; exit 1 ;;
    esac
}

if [ $# -gt 1 ]; then
    echo "Error: provide at most one directory."
    usage
    exit 1
elif [ $# -eq 1 ]; then
    SRCS=("$1")
else
    menu
fi

for d in "${SRCS[@]}"; do
    if [ ! -d "$d" ]; then
        echo "Error: $d is not an existing directory."
        exit 1
    fi
done

if [ -z "$REPO" ]; then
    echo "Error: no repository given (use -r or set BORG_REPO)."
    exit 1
fi

if [ "$VERIFY" -eq 1 ] && [ "$CHECK" -eq 0 ]; then
    echo "Error: -V requires -c."
    exit 1
fi

ABS=()
for d in "${SRCS[@]}"; do ABS+=("$(realpath "$d")"); done
SRC="${ABS[*]}"
PREFIX="${PREFIX:-$(basename "${ABS[0]}")}"
export BORG_REPO="$REPO"

# Refuse to run twice at once for the same source (e.g. overlapping cron jobs)
LOCK="/tmp/borg_backup_$(echo "$PREFIX" | tr '/' '_').lock"
exec 9> "$LOCK"
if ! flock -n 9; then
    echo "Error: another backup with prefix $PREFIX is already running."
    exit 1
fi

if [ -n "$HOOK" ]; then
    echo "Running pre-backup hook: $HOOK"
    bash -c "$HOOK"
fi

echo "Backing up $SRC to $REPO as ${PREFIX}-<now>"

# exit code 1 is a warning (e.g. a file changed while being read): keep going
# but report it at the end; 2+ is a real error and aborts via set -e
rc=0
borg create \
    --verbose --stats --progress \
    --compression auto,zstd \
    --exclude-caches \
    "::${PREFIX}-{now:%Y-%m-%d_%H:%M:%S}" \
    "${ABS[@]}" || rc=$?
if [ "$rc" -gt 1 ]; then
    echo "Error: borg create failed (exit $rc)."
    exit "$rc"
fi

if [ "$PRUNE" -eq 1 ]; then
    echo "Pruning old archives with prefix ${PREFIX}-"
    borg prune \
        --verbose --list \
        --glob-archives "${PREFIX}-*" \
        --keep-daily 7 --keep-weekly 4 --keep-monthly 6
    echo "Compacting repository to free space"
    borg compact
fi

if [ "$CHECK" -eq 1 ]; then
    if [ "$VERIFY" -eq 1 ]; then
        echo "Checking repository and verifying data (slow)"
        borg check --verbose --verify-data
    else
        echo "Checking repository"
        borg check --verbose
    fi
fi

if [ "$rc" -eq 1 ]; then
    echo "Done, but borg reported warnings (see above)."
    exit 1
fi
echo "Done."
