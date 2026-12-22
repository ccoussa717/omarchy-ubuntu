# Plugins added before the Ubuntu port adapted them on install.
for plugin in "$HOME"/.config/omarchy/plugins/*/; do
  [[ ! -d $plugin/.git ]] || omarchy-ubuntu-qml-compat plugin "${plugin%/}"
done
