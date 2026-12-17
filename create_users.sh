#!/bin/bash
# create_users.sh - bulk user creation from an HR CSV file
# Author: Nafeesa Naveed
# Usage:  sudo ./create_users.sh users.csv
# CSV format (first line is a header):
#   username,fullname,group

LOG_FILE="/var/log/create_users.log"
created=0
skipped=0

log() {
    # Write a timestamped line to the log file and to the screen
    local msg="$(date '+%Y-%m-%d %H:%M:%S') $*"
    echo "$msg" >> "$LOG_FILE"
    echo "$msg"
}

# 1. Must be run as root
if [[ $EUID -ne 0 ]]; then
    echo "ERROR: this script must be run as root (use sudo)." >&2
    exit 1
fi

# 1. A readable, non-empty CSV file must be given
CSV_FILE="$1"
if [[ -z "$CSV_FILE" ]]; then
    echo "ERROR: no CSV file given. Usage: $0 users.csv" >&2
    exit 1
fi
if [[ ! -f "$CSV_FILE" || ! -r "$CSV_FILE" || ! -s "$CSV_FILE" ]]; then
    echo "ERROR: '$CSV_FILE' is not a valid (existing, readable, non-empty) file." >&2
    exit 1
fi

touch "$LOG_FILE" && chmod 600 "$LOG_FILE"
log "START run with file $CSV_FILE"

# 2. Read the CSV line by line and skip the header (tail -n +2)
while IFS=',' read -r username fullname group; do
    # remove Windows line endings and surrounding spaces
    username=$(echo "$username" | tr -d '\r' | xargs)
    fullname=$(echo "$fullname" | tr -d '\r' | xargs)
    group=$(echo "$group" | tr -d '\r' | xargs)

    # skip empty or incomplete lines
    if [[ -z "$username" || -z "$group" ]]; then
        log "SKIP  invalid line (username='$username' group='$group')"
        continue
    fi

    # 2. Create the group if it does not exist
    if ! getent group "$group" > /dev/null; then
        groupadd "$group"
        log "GROUP created group '$group'"
    fi

    # 3. Skip users that already exist instead of failing
    if id "$username" &> /dev/null; then
        log "SKIP  user '$username' already exists"
        skipped=$((skipped + 1))
        continue
    fi

    # 3. Home directory, Bash shell, full name and primary group
    if useradd -m -s /bin/bash -c "$fullname" -g "$group" "$username"; then
        # 4. Random temporary password and forced change at first login
        temp_pass=$(openssl rand -base64 12)
        echo "$username:$temp_pass" | chpasswd
        chage -d 0 "$username"
        log "CREATE user '$username' ($fullname) group '$group' - temporary password set, must change at first login"
        echo "         temporary password for $username: $temp_pass"
        created=$((created + 1))
    else
        log "ERROR could not create user '$username'"
    fi
done < <(tail -n +2 "$CSV_FILE")

# 4. Final summary
log "SUMMARY created=$created skipped=$skipped"
echo "----------------------------------------"
echo " Users created : $created"
echo " Users skipped : $skipped"
echo " Log file      : $LOG_FILE"
echo "----------------------------------------"
