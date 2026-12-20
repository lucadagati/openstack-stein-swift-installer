# Reference deployment captures

Four real VMs where OpenStack Stein / Swift deployments related to this installer were actually run, kept here as reference captures: one per subfolder (`Openstack_Swift/`, `OSswift_104/`, `Swift/`, `controller/`). Each is a **different, independent deployment** (verified by content hash — they are not duplicates of each other), captured to document real post-install state and help debug a divergent deployment.

## What is in each subfolder

| Path | Content |
|---|---|
| `Vagrantfile`, `provision.sh` | Reconstruct an equivalent VM from scratch with Vagrant + the recorded package set. |
| `etc/` | A full copy of the VM's `/etc` after installation, **with every credential redacted** (see below). |
| `pacchetti_installati.txt`, `pacchetti_espliciti_apt.txt` | Full and explicitly-installed `apt` package lists. |
| `etc_os-release`, `info.xml` | OS identification and original VM metadata. |
| `esplora.txt` | A filesystem tree snapshot taken at capture time. |
| `README.md` | Exact source path and the local archive's SHA-256, for integrity verification. |

## What is deliberately NOT here

Each VM's full local capture also contained, and is **not** published here:

- A MariaDB/MySQL data directory dump (Keystone/Swift database rows — operational state, not reproducibility material).
- The VM user's home directory (shell history, dotfiles — not reviewed for personal content).
- Logs, cron spool and other directories with no reproducibility value.

Anyone who needs a full capture can ask the author for the local archive; each subfolder's own README records its SHA-256.

## Credential redaction

Every file under each `etc/` was scanned and automatically redacted before being committed: any `key = value`/`key: value` pair whose key matched `password`, `secret`, `token`, `*_key`, `jwt_secret`, `client_secret`, `api_secret`, `bind_credentials` (case-insensitive), and any `scheme://user:password@host` connection string, had its secret component replaced with the literal `REDACTED`. 134 values were redacted in `Openstack_Swift/`, `OSswift_104/` and `Swift/` each, 15 in `controller/`.

**All passwords found here are lab/test-only defaults, never values used on any production or externally reachable system.**
