#!/bin/bash
# Update the externally built containers of the media stack.
#
# Runs weekly on the server via launchd/com.dotfiles.media-server-update.plist.
# Backs up service data before each update. Rollback is manual, see
# docs/Docker-Services.md.

# launchd starts with a minimal PATH, and docker needs its credential helper
export PATH="/Applications/Docker.app/Contents/Resources/bin:/usr/bin:/bin:/usr/sbin:/sbin"

SERVICES="navidrome qbittorrent tunnel" # spotyist is built from its own repo
VOLUME="/Volumes/archive"
COMPOSE_FILE="$HOME/.dotfiles/docker-compose/media/compose.yml"
BACKUP_ROOT="$HOME/Backups/media-server"
LOG_FILE="$HOME/Library/Logs/media-server-update.log"
KEEP=4
HEALTH_TIMEOUT=180
STAMP="$(date '+%Y%m%d-%H%M%S')"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"; }

notify() {
    osascript -e "display notification \"$1\" with title \"Media server update\"" > /dev/null 2>&1
}

abort() {
    log "ERROR: $1"
    notify "$1"
    exit 1
}

compose() { docker compose -f "$COMPOSE_FILE" "$@"; }

# Host path mounted at the given container path
mount_source() {
    docker inspect -f "{{range .Mounts}}{{if eq .Destination \"$2\"}}{{.Source}}{{end}}{{end}}" "$1"
}

# Copy the data of a stopped service, so that no write is in progress
backup() {
    local service="$1" container="$2" dest="$BACKUP_ROOT/$STAMP" src
    case "$service" in
        navidrome)
            src="$(mount_source "$container" /data)"
            [ -f "$src/navidrome.db" ] || return 1
            mkdir -p "$dest/navidrome" && cp -p "$src"/navidrome.db* "$dest/navidrome/" || return 1
            [ "$(sqlite3 "$dest/navidrome/navidrome.db" 'pragma integrity_check;')" = "ok" ]
            ;;
        qbittorrent)
            src="$(mount_source "$container" /config)"
            [ -d "$src/qBittorrent" ] || return 1
            mkdir -p "$dest" && cp -Rp "$src" "$dest/qbittorrent"
            ;;
    esac
}

is_healthy() {
    local container
    container="$(compose ps -q "$1")"
    [ -n "$container" ] || return 1
    case "$1" in
        navidrome) curl -sf -m 5 -o /dev/null http://localhost:4533/ping ;;
        qbittorrent) [ "$(docker inspect -f '{{.State.Health.Status}}' "$container")" = "healthy" ] ;;
        tunnel) docker logs "$container" 2>&1 | grep -q "Registered tunnel connection" ;;
    esac
}

wait_healthy() {
    local deadline=$((SECONDS + HEALTH_TIMEOUT))
    until is_healthy "$1"; do
        [ "$SECONDS" -lt "$deadline" ] || return 1
        sleep 3
    done
}

update_service() {
    local service="$1" container image old new
    container="$(compose ps -q "$service")"
    if [ -z "$container" ]; then
        log "$service: not running, skipped"
        return 0
    fi

    image="$(compose config --images "$service")"
    if ! compose pull --quiet "$service" >> "$LOG_FILE" 2>&1; then
        log "ERROR: $service: pull failed, still on the old version"
        return 1
    fi

    old="$(docker inspect -f '{{.Image}}' "$container")"
    new="$(docker image inspect -f '{{.Id}}' "$image")"
    if [ -z "$old" ] || [ -z "$new" ]; then
        log "ERROR: $service: cannot read image ids"
        return 1
    fi
    if [ "$old" = "$new" ]; then
        log "$service: up to date"
        return 0
    fi

    log "$service: updating $old -> $new"
    if ! docker tag "$old" "${image%:*}:rollback-$STAMP" ||
        ! compose stop "$service" >> "$LOG_FILE" 2>&1 ||
        ! backup "$service" "$container"; then
        log "ERROR: $service: backup failed, restarting the old version"
        # Point the tag back, or the next boot would update without a backup
        docker tag "$old" "$image"
        docker start "$container" >> "$LOG_FILE" 2>&1
        return 1
    fi

    if ! compose up -d --no-deps "$service" >> "$LOG_FILE" 2>&1 || ! wait_healthy "$service"; then
        log "ERROR: $service: not healthy after the update, see rollback in docs/Docker-Services.md"
        return 1
    fi
    log "$service: updated"
}

# Keep the newest $KEEP backups and rollback images
prune() {
    local service repo old
    for old in $(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d \
        -name '[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]' \
        -exec basename {} \; 2> /dev/null | sort -r | tail -n +$((KEEP + 1))); do
        rm -rf "${BACKUP_ROOT:?}/$old"
    done
    for service in $SERVICES; do
        repo="$(compose config --images "$service")"
        repo="${repo%:*}"
        for old in $(docker images --format '{{.Tag}}' "$repo" | grep '^rollback-' | sort -r | tail -n +$((KEEP + 1))); do
            docker rmi "$repo:$old" >> "$LOG_FILE" 2>&1
        done
    done
}

mkdir -p "$BACKUP_ROOT" && chmod 700 "$BACKUP_ROOT"
log "=== Update started ==="

# Navidrome purges missing files, so never restart it without the library
mount | grep -q " on $VOLUME " || abort "$VOLUME is not mounted, nothing updated"
docker info > /dev/null 2>&1 || abort "Docker is not running, nothing updated"

failed=""
for service in $SERVICES; do
    update_service "$service" || failed="$failed $service"
done

[ -z "$failed" ] || abort "Failed:$failed. See $LOG_FILE"
prune
log "=== Update finished ==="
