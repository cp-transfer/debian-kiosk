#!/bin/bash
set -e

# ==================================================
# CP COMPANY KIOSK - FIREFOX INSTALLER
# ==================================================

KIOSK="/opt/kiosk"
FIREFOX_SOURCE="$KIOSK/firefox"
FIREFOX_DIR="/opt/firefox"

PROFILE_NAME="CP Company Kiosk"
PROFILE_DIR_NAME="cpcompany-kiosk"

KIOSK_USER="cpcompany"
USER_HOME="/home/$KIOSK_USER"
MOZILLA_DIR="$USER_HOME/.mozilla/firefox"
PROFILE_DIR="$MOZILLA_DIR/$PROFILE_DIR_NAME"

echo "========================================"
echo " CP COMPANY - Firefox installer"
echo "========================================"
echo

# --------------------------------------------------
# Requirements
# --------------------------------------------------

if [[ "$EUID" -ne 0 ]]; then
    exec sudo bash "$0" "$@"
fi

if ! id "$KIOSK_USER" >/dev/null 2>&1; then
    echo "ERROR: User '$KIOSK_USER' does not exist."
    exit 1
fi

for cmd in wget tar python3 runuser pgrep pkill; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "ERROR: Required command not found: $cmd"
        exit 1
    fi
done

# --------------------------------------------------
# Source validation
# --------------------------------------------------

echo "==> Checking Firefox deployment files"

REQUIRED_FILES=(
    "$FIREFOX_SOURCE/user.js"
    "$FIREFOX_SOURCE/userChrome.css"
    "$FIREFOX_SOURCE/toolbar-state.json"
    "$FIREFOX_SOURCE/bookmarks.txt"
    "$FIREFOX_SOURCE/extensions/close-window-button@nanpuyue.com.xpi"
    "$FIREFOX_SOURCE/extensions/langpack-es-MX@firefox.mozilla.org.xpi"
    "$FIREFOX_SOURCE/extensions/uBlock0@raymondhill.net.xpi"
)

for file in "${REQUIRED_FILES[@]}"; do
    if [ ! -f "$file" ]; then
        echo "ERROR: Missing deployment file:"
        echo "  $file"
        exit 1
    fi
done

# --------------------------------------------------
# Protect an existing kiosk profile from redeployment
# --------------------------------------------------

INSTALL_MARKER="/var/lib/cpcompany/firefox-install.complete"

if [ -f "$INSTALL_MARKER" ] && [ -x "$FIREFOX_DIR/firefox" ] && [ -d "$PROFILE_DIR" ]; then
    echo "Firefox kiosk installation is already complete."
    echo "Existing profile will be preserved."
    "$FIREFOX_DIR/firefox" --version
    exit 0
fi

if [ -e "$PROFILE_DIR" ]; then
    echo "ERROR: Firefox kiosk profile already exists but has no"
    echo "       completed-install marker:"
    echo "       $PROFILE_DIR"
    echo
    echo "To protect existing Firefox data, this installer will not"
    echo "delete or replace that profile automatically."
    exit 1
fi

# --------------------------------------------------
# Do not replace Firefox while running
# --------------------------------------------------

if pgrep -u "$KIOSK_USER" -x firefox >/dev/null 2>&1; then
    echo "ERROR: Firefox is currently running for $KIOSK_USER."
    echo "Close Firefox and run the installer again."
    exit 1
fi

# --------------------------------------------------
# Download and install current Mozilla Firefox
# --------------------------------------------------

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo
echo "==> Downloading current Mozilla Firefox"

wget -q --show-progress \
    -O "$TMP_DIR/firefox.tar.xz" \
    "https://download.mozilla.org/?product=firefox-latest-ssl&os=linux64&lang=en-US"

echo
echo "==> Extracting Firefox"

tar -xJf "$TMP_DIR/firefox.tar.xz" -C "$TMP_DIR"

if [ ! -x "$TMP_DIR/firefox/firefox" ]; then
    echo "ERROR: Firefox binary was not found after extraction."
    exit 1
fi

echo "==> Installing Firefox to $FIREFOX_DIR"

rm -rf "$FIREFOX_DIR"
mv "$TMP_DIR/firefox" "$FIREFOX_DIR"

chown -R root:root "$FIREFOX_DIR"
chmod -R a+rX "$FIREFOX_DIR"

# --------------------------------------------------
# System launcher
# --------------------------------------------------

echo
echo "==> Creating Firefox launcher"

ln -sfn "$FIREFOX_DIR/firefox" /usr/local/bin/firefox

# --------------------------------------------------
# Prepare Mozilla directory
# --------------------------------------------------

echo
echo "==> Preparing Firefox profile"

mkdir -p "$USER_HOME/.mozilla"
mkdir -p "$MOZILLA_DIR"

chown "$KIOSK_USER:$KIOSK_USER" "$USER_HOME/.mozilla"
chown "$KIOSK_USER:$KIOSK_USER" "$MOZILLA_DIR"

# --------------------------------------------------
# Remove previous kiosk profile
# --------------------------------------------------

if [ -d "$PROFILE_DIR" ]; then
    echo "==> Removing previous kiosk profile"
    rm -rf "$PROFILE_DIR"
fi

# --------------------------------------------------
# Register kiosk profile
# --------------------------------------------------

echo "==> Registering Firefox profile"

python3 - \
    "$MOZILLA_DIR/profiles.ini" \
    "$PROFILE_NAME" \
    "$PROFILE_DIR_NAME" \
    <<'PY'

import sys

profiles_ini = sys.argv[1]
profile_name = sys.argv[2]
profile_path = sys.argv[3]

try:
    with open(profiles_ini, "r", encoding="utf-8") as f:
        lines = f.readlines()
except FileNotFoundError:
    lines = []

# --------------------------------------------------
# Parse existing profile blocks
# --------------------------------------------------

blocks = []
current = []

for line in lines:
    if line.startswith("[") and current:
        blocks.append(current)
        current = []

    current.append(line)

if current:
    blocks.append(current)

# Remove an existing CP Company Kiosk profile only.
filtered = []

for block in blocks:
    block_text = "".join(block)

    if (
        f"Name={profile_name}\n" in block_text
        or f"Name={profile_name}\r\n" in block_text
    ):
        continue

    filtered.append(block)

# --------------------------------------------------
# Determine next profile section number
# --------------------------------------------------

used_numbers = []

for block in filtered:
    for line in block:
        if line.startswith("[Profile"):
            try:
                number = int(
                    line.split("Profile", 1)[1]
                    .split("]", 1)[0]
                )
                used_numbers.append(number)
            except ValueError:
                pass

next_number = 0

while next_number in used_numbers:
    next_number += 1

# --------------------------------------------------
# Add kiosk profile
# --------------------------------------------------

filtered.append([
    f"[Profile{next_number}]\n",
    f"Name={profile_name}\n",
    "IsRelative=1\n",
    f"Path={profile_path}\n",
    "Default=1\n",
])

# --------------------------------------------------
# Update Firefox install-specific default
# --------------------------------------------------

for block in filtered:
    is_install = False
    is_kiosk_install = False

    for line in block:
        if line.startswith("[Install"):
            is_install = True

        if line.strip() == "Default=ufhsbph4.CP Clean Test":
            is_kiosk_install = True

    if is_install and is_kiosk_install:
        for i, line in enumerate(block):
            if line.startswith("Default="):
                block[i] = f"Default={profile_path}\n"

# --------------------------------------------------
# Make kiosk profile the default
# --------------------------------------------------

output = []

for block in filtered:
    is_profile = False
    is_kiosk = False

    for line in block:
        if line.startswith("[Profile"):
            is_profile = True

        if line.strip() == f"Name={profile_name}":
            is_kiosk = True

    for line in block:
        if is_profile and line.startswith("Default="):
            if is_kiosk:
                output.append("Default=1\n")
            else:
                output.append("Default=0\n")
        else:
            output.append(line)

# Add General section if one does not already exist.
if not any(
    line.strip() == "[General]"
    for line in output
):
    output.extend([
        "[General]\n",
        "StartWithLastProfile=1\n",
        "Version=2\n",
    ])

with open(profiles_ini, "w", encoding="utf-8") as f:
    f.writelines(output)

PY

# --------------------------------------------------
# Set Firefox install-specific default profile
# --------------------------------------------------

echo "==> Setting Firefox default profile"

python3 - \
    "$MOZILLA_DIR/installs.ini" \
    "$PROFILE_DIR_NAME" \
    <<'PY'

import sys

installs_ini = sys.argv[1]
profile_path = sys.argv[2]

try:
    with open(installs_ini, "r", encoding="utf-8") as f:
        lines = f.readlines()
except FileNotFoundError:
    lines = []

# --------------------------------------------------
# Parse install sections
# --------------------------------------------------

blocks = []
current = []

for line in lines:
    if line.startswith("[") and current:
        blocks.append(current)
        current = []

    current.append(line)

if current:
    blocks.append(current)

# --------------------------------------------------
# Select the install section belonging to
# the currently installed Firefox.
#
# Mozilla Firefox uses an installation hash
# as the section name. We preserve all other
# installations, including ESR.
# --------------------------------------------------

install_blocks = []

for block in blocks:
    if block and block[0].startswith("[") and block[0].endswith("]\n"):
        section = block[0].strip()[1:-1]

        if section not in ("", "General"):
            install_blocks.append(block)

# The newly installed Mozilla Firefox is the
# installation represented by the existing
# non-ESR install section.
#
# Prefer a section whose current Default profile
# is not an ESR profile.
target_block = None

for block in install_blocks:
    for line in block:
        if line.startswith("Default="):
            default = line.split("=", 1)[1].strip()

            if not default.endswith(".default-esr"):
                target_block = block
                break

    if target_block is not None:
        break

# If no suitable existing section exists,
# create a new install section using a hash
# derived from the Firefox installation path.
if target_block is None:
    import hashlib
    import os

    install_path = os.path.realpath("/opt/firefox")
    install_id = hashlib.sha256(
        install_path.encode("utf-8")
    ).hexdigest()[:16].upper()

    target_block = [
        f"[{install_id}]\n",
        f"Default={profile_path}\n",
        "Locked=1\n",
    ]

    blocks.append(target_block)

else:
    new_block = []

    for line in target_block:
        if line.startswith("Default="):
            new_block.append(
                f"Default={profile_path}\n"
            )
        else:
            new_block.append(line)

    # Replace the original block.
    index = blocks.index(target_block)
    blocks[index] = new_block

# --------------------------------------------------
# Write file
# --------------------------------------------------

with open(installs_ini, "w", encoding="utf-8") as f:
    for block in blocks:
        f.writelines(block)

PY

# --------------------------------------------------
# Create profile directory
# --------------------------------------------------

mkdir -p "$PROFILE_DIR"
chown -R "$KIOSK_USER:$KIOSK_USER" "$PROFILE_DIR"

# --------------------------------------------------
# Deploy user.js
# --------------------------------------------------

echo
echo "==> Installing Firefox preferences"

install -o "$KIOSK_USER" -g "$KIOSK_USER" -m 0644 \
    "$FIREFOX_SOURCE/user.js" \
    "$PROFILE_DIR/user.js"

# --------------------------------------------------
# Deploy userChrome.css
# --------------------------------------------------

echo "==> Installing Firefox custom CSS"

mkdir -p "$PROFILE_DIR/chrome"
chown "$KIOSK_USER:$KIOSK_USER" "$PROFILE_DIR/chrome"

install -o "$KIOSK_USER" -g "$KIOSK_USER" -m 0644 \
    "$FIREFOX_SOURCE/userChrome.css" \
    "$PROFILE_DIR/chrome/userChrome.css"

# --------------------------------------------------
# Deploy exact extensions
# --------------------------------------------------

echo "==> Installing Firefox extensions"

rm -rf "$PROFILE_DIR/extensions"
mkdir -p "$PROFILE_DIR/extensions"
chown "$KIOSK_USER:$KIOSK_USER" "$PROFILE_DIR/extensions"

for xpi in "$FIREFOX_SOURCE"/extensions/*.xpi; do
    install -o "$KIOSK_USER" -g "$KIOSK_USER" -m 0644 \
        "$xpi" \
        "$PROFILE_DIR/extensions/$(basename "$xpi")"
done

# --------------------------------------------------
# Deploy toolbar customization
# --------------------------------------------------

echo "==> Installing toolbar configuration"

python3 - \
    "$FIREFOX_SOURCE/toolbar-state.json" \
    "$PROFILE_DIR/user.js" \
    <<'PY'

import json
import sys

toolbar_file = sys.argv[1]
userjs_file = sys.argv[2]

with open(toolbar_file, "r", encoding="utf-8") as f:
    toolbar_state = json.load(f)

toolbar_json = json.dumps(
    toolbar_state,
    separators=(",", ":"),
    ensure_ascii=False
)

pref_value = json.dumps(
    toolbar_json,
    ensure_ascii=False
)

with open(userjs_file, "a", encoding="utf-8") as f:
    f.write("\n// Toolbar layout\n")
    f.write(
        'user_pref("browser.uiCustomization.state", '
        + pref_value
        + ');\n'
    )

PY

# --------------------------------------------------
# Initialize profile
# --------------------------------------------------

echo
echo "==> Initializing Firefox profile"

sudo -u "$KIOSK_USER" \
    "$FIREFOX_DIR/firefox" \
    -no-remote \
    -profile "$PROFILE_DIR" \
    -headless \
    about:blank \
    >"$TMP_DIR/firefox-init.log" 2>&1 &

FIREFOX_PID=$!

# Wait for places.sqlite to be created.
PLACES_CREATED=0

for i in $(seq 1 30); do

    if [ -s "$PROFILE_DIR/places.sqlite" ]; then
        PLACES_CREATED=1
        break
    fi

    if ! kill -0 "$FIREFOX_PID" >/dev/null 2>&1; then
        break
    fi

    sleep 1
done

if [ "$PLACES_CREATED" -ne 1 ]; then
    echo "ERROR: Firefox did not create places.sqlite."
    echo
    echo "Firefox initialization log:"
    cat "$TMP_DIR/firefox-init.log"

    kill "$FIREFOX_PID" >/dev/null 2>&1 || true
    wait "$FIREFOX_PID" >/dev/null 2>&1 || true

    exit 1
fi

echo "==> Firefox Places database created"

# Give Firefox time to finish writing the Places database.
sleep 5

# Shut Firefox down.
kill "$FIREFOX_PID" >/dev/null 2>&1 || true

# Wait for Firefox to actually exit.
for i in $(seq 1 20); do

    if ! kill -0 "$FIREFOX_PID" >/dev/null 2>&1; then
        break
    fi

    sleep 1
done

wait "$FIREFOX_PID" >/dev/null 2>&1 || true

# Make sure no Firefox process remains.
pkill -u "$KIOSK_USER" -x firefox >/dev/null 2>&1 || true

sleep 2

# Verify the Places schema after Firefox has stopped.
if ! python3 - "$PROFILE_DIR/places.sqlite" <<'PY'
import sqlite3
import sys

db = sys.argv[1]

conn = sqlite3.connect(db)
cur = conn.cursor()

cur.execute("""
    SELECT 1
    FROM sqlite_master
    WHERE type='table'
    AND name='moz_bookmarks'
    LIMIT 1
""")

if cur.fetchone() is None:
    conn.close()
    sys.exit(1)

conn.close()
PY
then
    echo "ERROR: Firefox Places database is missing moz_bookmarks."
    exit 1
fi

echo "==> Firefox Places database initialized"

# --------------------------------------------------
# Install bookmarks
# --------------------------------------------------

echo
echo "==> Installing custom bookmarks"

python3 - \
    "$PROFILE_DIR/places.sqlite" \
    "$FIREFOX_SOURCE/bookmarks.txt" \
    <<'PY'

import sqlite3
import sys
import time
import secrets
import string

db_path = sys.argv[1]
bookmarks_file = sys.argv[2]

GUID_ALPHABET = (
    string.ascii_letters +
    string.digits +
    "-_"
)

def make_guid():
    return "".join(
        secrets.choice(GUID_ALPHABET)
        for _ in range(12)
    )

# --------------------------------------------------
# Read bookmark source
# --------------------------------------------------

bookmarks = []

with open(bookmarks_file, "r", encoding="utf-8") as f:
    for line in f:
        line = line.strip()

        if not line or line.startswith("#"):
            continue

        if "|" not in line:
            continue

        title, url = line.split("|", 1)

        title = title.strip()
        url = url.strip()

        if title and url:
            bookmarks.append((title, url))

conn = sqlite3.connect(db_path)

cur = conn.cursor()

# --------------------------------------------------
# Locate bookmark toolbar
# --------------------------------------------------

cur.execute("""
    SELECT id
    FROM moz_bookmarks
    WHERE guid = 'toolbar_____'
    LIMIT 1
""")

row = cur.fetchone()

if not row:
    raise RuntimeError(
        "Firefox bookmark toolbar was not found."
    )

toolbar_id = row[0]

# --------------------------------------------------
# Inspect database schema
# --------------------------------------------------

cur.execute("PRAGMA table_info(moz_places)")
places_columns = {
    row[1] for row in cur.fetchall()
}

cur.execute("PRAGMA table_info(moz_bookmarks)")
bookmark_columns = {
    row[1] for row in cur.fetchall()
}

now = int(time.time() * 1_000_000)

# --------------------------------------------------
# Insert bookmarks
# --------------------------------------------------

for position, (title, url) in enumerate(bookmarks):

    # Remove an existing bookmark for this URL
    # from the toolbar.
    cur.execute("""
        DELETE FROM moz_bookmarks
        WHERE parent = ?
        AND fk IN (
            SELECT id
            FROM moz_places
            WHERE url = ?
        )
    """, (toolbar_id, url))

    # Look for existing Places entry.
    cur.execute("""
        SELECT id
        FROM moz_places
        WHERE url = ?
        LIMIT 1
    """, (url,))

    row = cur.fetchone()

    if row:
        place_id = row[0]

        # Update title where supported.
        if "title" in places_columns:
            cur.execute(
                "UPDATE moz_places SET title = ? WHERE id = ?",
                (title, place_id)
            )

    else:
        place_values = {
            "url": url,
            "title": title,
            "rev_host": "",
            "visit_count": 0,
            "hidden": 0,
            "typed": 0,
            "frecency": -1,
            "guid": make_guid(),
            "foreign_count": 0,
            "url_hash": 0,
            "description": None,
            "preview_image_url": None,
        }

        columns = []
        values = []

        for column, value in place_values.items():
            if column in places_columns:
                columns.append(column)
                values.append(value)

        placeholders = ",".join(
            "?" for _ in values
        )

        cur.execute(
            f"""
            INSERT INTO moz_places
            ({",".join(columns)})
            VALUES ({placeholders})
            """,
            values
        )

        place_id = cur.lastrowid

    # --------------------------------------------------
    # Bookmark record
    # --------------------------------------------------

    bookmark_values = {
        "type": 1,
        "fk": place_id,
        "parent": toolbar_id,
        "position": position,
        "title": title,
        "keyword_id": None,
        "folder_type": None,
        "dateAdded": now,
        "lastModified": now,
        "guid": make_guid(),
        "syncStatus": 0,
        "syncChangeCounter": 1,
    }

    columns = []
    values = []

    for column, value in bookmark_values.items():
        if column in bookmark_columns:
            columns.append(column)
            values.append(value)

    placeholders = ",".join(
        "?" for _ in values
    )

    cur.execute(
        f"""
        INSERT INTO moz_bookmarks
        ({",".join(columns)})
        VALUES ({placeholders})
        """,
        values
    )

conn.commit()
conn.close()

PY

# --------------------------------------------------
# Final ownership
# --------------------------------------------------

chown -R "$KIOSK_USER:$KIOSK_USER" "$PROFILE_DIR"
chown "$KIOSK_USER:$KIOSK_USER" "$MOZILLA_DIR/profiles.ini"

# --------------------------------------------------
# Verification
# --------------------------------------------------

echo
echo "==> Verifying Firefox deployment"

if [ ! -f "$PROFILE_DIR/user.js" ]; then
    echo "ERROR: user.js missing."
    exit 1
fi

if [ ! -f "$PROFILE_DIR/chrome/userChrome.css" ]; then
    echo "ERROR: userChrome.css missing."
    exit 1
fi

if [ ! -f "$PROFILE_DIR/places.sqlite" ]; then
    echo "ERROR: places.sqlite missing."
    exit 1
fi

EXTENSION_COUNT="$(
    find "$PROFILE_DIR/extensions" \
        -maxdepth 1 \
        -type f \
        -name '*.xpi' \
        | wc -l
)"

if [ "$EXTENSION_COUNT" -ne 3 ]; then
    echo "ERROR: Expected 3 Firefox extensions, found $EXTENSION_COUNT."
    exit 1
fi

# --------------------------------------------------
# Verification output
# --------------------------------------------------

echo
echo "========================================"
echo " Firefox installation: OK"
echo "========================================"
echo

echo "Firefox version:"
"$FIREFOX_DIR/firefox" --version

echo
echo "Firefox binary:"
readlink -f "$(command -v firefox)"

echo
echo "Firefox profile:"
echo "$PROFILE_DIR"

echo
echo "Extensions:"
find "$PROFILE_DIR/extensions" \
    -maxdepth 1 \
    -type f \
    -name '*.xpi' \
    -printf '  %f\n' \
    | sort

echo
echo "Bookmarks:"

python3 - "$PROFILE_DIR/places.sqlite" <<'PY'

import sqlite3
import sys

conn = sqlite3.connect(sys.argv[1])
cur = conn.cursor()

cur.execute("""
    SELECT b.position, b.title, p.url
    FROM moz_bookmarks b
    JOIN moz_places p
      ON p.id = b.fk
    WHERE b.parent = (
        SELECT id
        FROM moz_bookmarks
        WHERE guid = 'toolbar_____'
        LIMIT 1
    )
    AND b.type = 1
    ORDER BY b.position
""")

for position, title, url in cur.fetchall():
    print(
        f"  {position}: {title} -> {url}"
    )

conn.close()

PY

mkdir -p "$(dirname "$INSTALL_MARKER")"
touch "$INSTALL_MARKER"

echo
echo "========================================"
echo " Firefox deployment complete"
echo "========================================"
