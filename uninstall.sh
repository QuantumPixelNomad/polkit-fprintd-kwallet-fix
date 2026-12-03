#!/usr/bin/env bash
# Remove the polkit-1 PAM override. Run with: sudo ./uninstall.sh
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Please run as root: sudo ./uninstall.sh" >&2
    exit 1
fi

if [ -e /etc/pam.d/polkit-1.orig ]; then
    mv -f /etc/pam.d/polkit-1.orig /etc/pam.d/polkit-1
    echo "Restored previous /etc/pam.d/polkit-1 from backup."
else
    rm -f /etc/pam.d/polkit-1
    echo "Removed /etc/pam.d/polkit-1; vendor /usr/lib/pam.d/polkit-1 is active again."
fi
