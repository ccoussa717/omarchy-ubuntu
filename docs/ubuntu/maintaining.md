# Maintaining the Ubuntu port

The port has its own version (`VERSION`). `packaging/ubuntu/UPSTREAM` names the
Omarchy release it is built on. A new Omarchy release is a minor bump; fixes to
the port alone are a patch bump.

## Bringing in a new Omarchy release

```bash
cd packaging/ubuntu/scripts
./sync-upstream.sh check      # is there one?
./sync-upstream.sh prepare    # our changes on top of it, in a new worktree
```

`prepare` writes `packaging/ubuntu/dist/sync-report.md` in the worktree. In that
worktree:

1. Resolve the conflicts it lists.
2. If the Hyprland stack or Quickshell changed, refresh `packaging/ubuntu/patches`
   from [omarchy-pkgs](https://github.com/omacom/omarchy-pkgs).
3. Copy the new migrations that apply on Ubuntu into `migrations-ubuntu/`.
4. Add new base packages to `pkg-map.tsv`, `pkg-map.json` and `install/ubuntu/install.sh`.
5. Build with `build-all.sh`. Unchanged packages are reused.
6. Write the changelog entry and update the README.
7. Test in clean VMs: `packaging/ubuntu/test/vm.sh fresh` and `vm.sh upgrade`.
8. `./sync-upstream.sh finish`

## Releasing

```bash
./release.sh bundle     # packs the .debs, pins their checksum; commit the result
./release.sh publish    # public: tag, release, then the ubuntu branch
```

The branch moves last, because installs read it.

## How the pieces fit

| File | Purpose |
| :--- | :--- |
| `packaging/ubuntu/scripts/packages.tsv` | The version of every package we build |
| `packaging/ubuntu/pkg-map.tsv` | Arch package names to Ubuntu ones |
| `packaging/ubuntu/extras.tsv` | Packages Ubuntu lacks, pinned to a checksum |
| `migrations-ubuntu/` | The only migrations that run on Ubuntu |
| `install/ubuntu/compat/pacman` | Turns plugins' `pacman` calls into `apt` |
| `bin/omarchy-ubuntu-qml-compat` | Lets QML for newer Qt load on Qt 6.10 |
