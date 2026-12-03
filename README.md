# Workaround: KDE polkit dialog ignores a successful fingerprint scan

On Kubuntu / Ubuntu with KDE Plasma and an enrolled fingerprint, the polkit
"Authentication Required" dialog (`polkit-kde-authentication-agent-1`) appears
to ignore a successful fingerprint scan: nothing visibly happens, and the
dialog only closes after pressing **OK** (even with an empty password field).
Pressing OK *before* scanning makes the dialog close automatically after the
scan. Authentication itself succeeds in both cases.

## Root cause

`/etc/pam.d/common-auth` (managed by `pam-auth-update`, profile `kde-kwallet`)
ends with:

```
auth	optional     pam_kwallet5.so
```

After `pam_fprintd.so` succeeds, no password (`PAM_AUTHTOK`) exists in the PAM
stack, so `pam_kwallet5` issues a second `Password:` prompt through the PAM
conversation. The polkit helper only runs `pam_authenticate` +
`pam_acct_mgmt` (never `pam_open_session`), so this prompt can never unlock
anything — but the PAM stack blocks on it until the dialog submits a
response. The KDE dialog does not visibly surface this second request, so a
successful scan looks like "nothing happened". Pressing OK submits an empty
response, `pam_kwallet5` logs "Empty or missing password, doing nothing", and
the stack completes. If OK was pressed first, the empty response is already
queued and is consumed instantly when the scan succeeds — hence the dialog
then closes by itself.

Sanitized journal excerpt (finger scanned first, OK pressed afterwards):

```
polkit-kde-authentication-agent-1: Info: "Place your right index finger on the fingerprint reader"
polkit-agent-helper-1: pam_kwallet5(polkit-1:auth): pam_kwallet5: pam_sm_authenticate
polkit-agent-helper-1: pam_kwallet5(polkit-1:auth): pam_kwallet5: Couldn't get password (it is empty)
polkit-kde-authentication-agent-1: Request: "Password: " echo: false
polkit-kde-authentication-agent-1: Dialog accepted
polkit-agent-helper-1: pam_kwallet5(polkit-1:auth): pam_kwallet5: Empty or missing password, doing nothing
polkit-kde-authentication-agent-1: Completed: true
```

The same root cause affects other non-login PAM services (e.g. an extra
`Password:` prompt after a fingerprint scan in `sudo`/`su`), and was reported
for the lock screen in
[Launchpad #2172578](https://bugs.launchpad.net/ubuntu/+source/kscreenlocker/+bug/2172578).
Related KDE reports about the fprintd/polkit dialog interaction:
[bug 494168](https://bugs.kde.org/show_bug.cgi?id=494168),
[bug 508342](https://bugs.kde.org/show_bug.cgi?id=508342).

## The workaround

Install a local override `/etc/pam.d/polkit-1` (shadowing the vendor file
`/usr/lib/pam.d/polkit-1`) whose auth stack is `common-auth` minus
`pam_kwallet5`. Everything else is unchanged.

This is safe for KWallet:

* the polkit agent helper never opens a PAM session, so the kwallet auth hook
  there had no effect anyway;
* wallet unlocking at login happens via `/etc/pam.d/sddm`, which includes
  `common-auth` and carries its own explicit `pam_kwallet5` lines.

### Install

```bash
sudo ./install.sh
```

No reboot or logout is needed; PAM configuration is read per authentication.
Test with `pkexec true` in a terminal, or any app that triggers the polkit
dialog: touch the sensor and the dialog should close on its own.

### Uninstall / rollback

```bash
sudo ./uninstall.sh
```

### Alternative (system-wide)

Disable the kwallet PAM profile everywhere instead of overriding one service:

```bash
sudo pam-auth-update --disable kde-kwallet
```

SDDM keeps its own kwallet lines, so login wallet-unlock still works. This
also removes the extra prompt after fingerprint scans in `sudo`/`su`. In that
case do not install the `polkit-1` override from this repository.

## Caveats

* The auth block in `polkit-1` is a copy of `common-auth` minus `pam_kwallet5`.
  If you change authentication settings with `pam-auth-update`, mirror those
  changes in `/etc/pam.d/polkit-1`.
* This is a workaround, not the upstream fix. The proper fixes are:
  `pam_kwallet5` not prompting when no password is available (compare
  `pam_gnome_keyring`, which does not prompt in that situation), and/or
  shipping the kwallet PAM lines only in login services instead of
  `common-auth`, and/or the polkit dialog visibly surfacing follow-up PAM
  prompts.

## Tested with

* Ubuntu 26.10 (Kubuntu), Plasma 6.7.5
* polkit-kde-agent-1 4:6.7.5, fprintd / libpam-fprintd 1.94.5
* libpam-kwallet5 4:6.7.5

License: CC0-1.0 (public domain dedication).
