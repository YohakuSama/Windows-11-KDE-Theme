#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Explicit recovery for systems modified by the retired PLM installer.
# Do not use an old binary backup across desktop upgrades or delete shared
# theme directories: they may now belong to the native theme package.
set -euo pipefail

PLM_BINARY="/usr/libexec/plasma-login-greeter"
GREETER_BACKUP="/var/lib/windows-modern/backup/greeter-kdeglobals"

if [ "$EUID" -ne 0 ]; then
    echo "Legacy PLM recovery requires root. Run sudo bash scripts/uninstall-greeter-system.sh." >&2
    exit 1
fi

if [ ! -e "${PLM_BINARY}.orig" ] && [ ! -e "$GREETER_BACKUP" ] && [ ! -e "$GREETER_BACKUP.none" ]; then
    echo "No legacy PLM backup was found. Nothing changed." >&2
    echo "If an older installer replaced the binary without a backup, reinstall its distribution package manually." >&2
    exit 1
fi

# Determine the actual installed package owner; never install a guessed
# display manager or replace a distribution file with an old saved binary.
if command -v rpm >/dev/null 2>&1; then
    package="$(rpm -qf --qf '%{NAME}\n' "$PLM_BINARY")" || exit 1
    if command -v zypper >/dev/null 2>&1; then
        reinstall=(zypper install --force)
    elif command -v dnf >/dev/null 2>&1; then
        reinstall=(dnf reinstall)
    else
        echo "No supported RPM package manager; reinstall $package manually." >&2
        exit 1
    fi
elif command -v pacman >/dev/null 2>&1; then
    package="$(pacman -Qoq "$PLM_BINARY")" || exit 1
    reinstall=(pacman -S)
elif command -v dpkg-query >/dev/null 2>&1; then
    owner="$(dpkg-query -S "$PLM_BINARY")" || exit 1
    package="${owner%%: /*}"
    reinstall=(apt-get install --reinstall)
else
    echo "No supported package manager; restore the distribution's login manager manually." >&2
    exit 1
fi

if [[ ! "$package" =~ ^[[:alnum:]][[:alnum:].+_:-]*$ ]]; then
    echo "Cannot identify a single installed package owner. No changes made." >&2
    exit 1
fi

echo "Reinstall the distribution package $package to recover its original greeter."
echo "Existing backups and theme files will be preserved. This does not change the active display manager."
read -r -p "Type YES to continue: " confirm
[ "$confirm" = YES ] || exit 1
"${reinstall[@]}" -- "$package"

echo "Distribution package reinstalled. Log out or reboot using your normal system procedure."
echo "Legacy backups have been preserved:"
echo "  ${PLM_BINARY}.orig (if present; do not copy across Plasma versions)"
echo "  $GREETER_BACKUP / $GREETER_BACKUP.none (if present)"
echo "If the old installer also changed the greeter account's settings, inspect these backups"
echo "and restore the original settings separately. Do not delete package-owned theme directories."
