# Lucky LXC x86_64 repair bundle

This bundle is for an x86_64 Linux LXC guest (for example, Debian under Proxmox VE).

## Important provenance

The upstream Lucky repository states that source published there only covers versions through 1.4.10; later releases are not open source. Therefore this bundle does **not** claim to compile the current Lucky application from source. It packages the official upstream Linux x86_64 v3.5.0 release binary and verifies its SHA-256 before packaging.

Upstream release: https://github.com/gdy666/lucky/releases/tag/v3.5.0

## Install

1. Extract this archive inside the LXC guest.
2. Review the scripts, then run as root:

   `bash ./install-lucky-lxc.sh`

The installer:
- backs up the existing executable under `/var/backups/lucky-lxc/`;
- replaces only the Lucky executable;
- does not delete or rewrite configuration/data;
- detects and restarts an existing `lucky.service` or `/etc/init.d/lucky`;
- rolls back the executable if the smoke test or recognized service restart fails.

If no recognized service manager is found, it does not invent a service definition. Run `bash ./diagnose-lucky-lxc.sh` and inspect the actual startup configuration first.

Default web port is commonly 16601, but the bundle does not change firewall rules or assume the port is unchanged.

**Back up your LXC before upgrades.** This is a repair package, not proof of successful installation in your particular guest.
