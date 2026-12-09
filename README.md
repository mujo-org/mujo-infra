# mujo-infra

Nix/NixOS configs and deployment for Mujo relays.

## Layout

| Path | What |
|---|---|
| `pkgs/simplexmq.nix` | `smp-server`, `xftp-server` and `xftp` built from [mujo-mq](https://github.com/mujo-org/mujo-mq) |
| `modules/smp-server.nix` | NixOS module `services.mujo-smp` (message relay) |
| `modules/xftp-server.nix` | NixOS module `services.mujo-xftp` (file relay) |
| `hosts/relay-ams1/` | First relay: Oracle Cloud A1 (aarch64), eu-amsterdam-1 |

## Package

`nix build .#mujo-mq` builds the servers on the nixos-23.11 Haskell package
set (GHC 9.6.3, as upstream CI). Versions that differ from that set are pinned
in `pkgs/simplexmq.nix` to what cabal resolves for mujo-mq, and the git
dependencies from mujo-mq's `cabal.project` are flake inputs. When mujo-mq
changes `cabal.project` (index-state, source-repository-package, package
flags), update both. mujo-mq is fetched with submodules (`cbits/blst`,
`cbits/libbbs`).

There is no binary cache for this package set: the first build compiles about
160 Haskell packages (about 1.5 h on 2 ARM cores).

## Relays

| Host | SMP | XFTP |
|---|---|---|
| relay-ams1 | `smp1.mujo.chat:5223` | `xftp1.mujo.chat:443` |

- Hand out SMP addresses with the explicit port `:5223`. SimpleX clients are
  moving to port 443 as the SMP default, which XFTP uses on this host.
- Creating queues and uploading files needs the server password (team only
  until release). Full addresses `smp://<fingerprint>:<password>@host:port`
  are shared out of band, never committed.
- Undelivered messages expire after 7 days, files after 48 hours.
- Keys are generated on the host at first start (`init`); a state dir with
  keys but without ini is refused, so a restore can never re-init and change
  the server identity. The CA private key (`ca.key`) is moved off the host
  after the first start and kept offline by the operator.
- State: `/var/lib/private/mujo-smp`, `/var/lib/private/mujo-xftp`. Losing it
  changes the server fingerprint; clients then need new addresses.
- Journald keeps 7 days. The servers log only aggregate daily stats.

## Deploy

First install (wipes the disk) with
[nixos-anywhere](https://github.com/nix-community/nixos-anywhere), from any
machine with Nix:

```sh
nixos-anywhere --flake .#relay-ams1 --copy-host-keys --target-host <user>@<ip>
```

The target is aarch64. Without an aarch64 builder, build
`nixosConfigurations.relay-ams1.config.system.build.{toplevel,diskoScript}`
on an aarch64 machine first and pass them with `--store-paths`.

Updates, on the host (git is installed for the submodule fetch):

```sh
sudo nixos-rebuild switch --flake path:/home/admin/mujo-infra#relay-ams1
```

Admin access: SSH as `admin`, keys in `hosts/relay-ams1/admin-keys.pub`.
Oracle's security list must allow TCP 22, 443 and 5223 inbound.

## License

The servers are AGPLv3 (mujo-mq). Both relays advertise the source at
https://github.com/mujo-org/mujo-mq.
