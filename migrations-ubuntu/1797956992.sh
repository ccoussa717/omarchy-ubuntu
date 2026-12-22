echo "Put back the Desktop, Templates and Public folders, and fix terminal colors"

# Until 0.1.3 the first login pointed these three at the home folder itself and
# removed them when empty, for every desktop on the machine.
user_dirs="${XDG_CONFIG_HOME:-$HOME/.config}/user-dirs.dirs"
if [[ $(grep -cE '^XDG_(DESKTOP|TEMPLATES|PUBLICSHARE)_DIR="\$HOME/?"$' "$user_dirs" 2>/dev/null) == 3 ]]; then
  for entry in DESKTOP:Desktop TEMPLATES:Templates PUBLICSHARE:Public; do
    name=$(gettext -d xdg-user-dirs "${entry#*:}" 2>/dev/null) || name=${entry#*:}
    mkdir -p "$HOME/$name"
    xdg-user-dirs-update --set "${entry%%:*}" "$HOME/$name"
  done
fi

mkdir -p ~/.config/btop/themes
[[ -e ~/.config/btop/themes/current.theme ]] || ln -sfn ~/.local/state/omarchy/current/theme/btop.theme ~/.config/btop/themes/current.theme

# Rewrites the terminals' colors from the fixed template. Not worth failing an update over.
omarchy-theme-refresh >/dev/null 2>&1 || true
