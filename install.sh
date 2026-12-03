#!/usr/bin/env bash
# Install the polkit-1 PAM override. Run with: sudo ./install.sh
set -euo pipefail
cd "$(dirname "$0")"

if [ "$(id -u)" -ne 0 ]; then
    echo "Please run as root: sudo ./install.sh" >&2
    exit 1
fi

if [ -e /etc/pam.d/polkit-1 ]; then
    echo "Existing /etc/pam.d/polkit-1 found; backing it up to /etc/pam.d/polkit-1.orig" >&2
    cp -a /etc/pam.d/polkit-1 /etc/pam.d/polkit-1.orig
fi

install -m 0644 -o root -g root polkit-1 /etc/pam.d/polkit-1
echo "Installed /etc/pam.d/polkit-1."
echo "No reboot needed. Test with: pkexec true (touch the fingerprint sensor)."
