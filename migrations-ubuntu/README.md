# Ubuntu migrations

`omarchy-migrate` runs the scripts here instead of `migrations/`, whose scripts
change Arch system files (pacman, Limine, mkinitcpio, `/etc`).

At each upstream sync, `sync-upstream.sh` lists the migrations upstream added.
Copy one here, under its original name, only if it applies on Ubuntu: usually
those that touch files under `~/.config`. Leave out anything that touches the
bootloader, disk encryption, sshd or Tailscale.
