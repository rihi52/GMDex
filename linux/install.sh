#!/bin/sh
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
if [ -x "$script_dir/GMDex" ] && [ -f "$script_dir/data/app_icon.png" ]; then
  bundle_dir=$script_dir
else
  bundle_dir=$script_dir/../build/linux/x64/release/bundle
fi

if [ ! -x "$bundle_dir/GMDex" ] || [ ! -f "$bundle_dir/data/app_icon.png" ]; then
  printf 'Linux bundle or icon not found. Build it first with: flutter build linux --release\n' >&2
  exit 1
fi

install_dir=$HOME/.local/opt/GMDex
applications_dir=${XDG_DATA_HOME:-"$HOME/.local/share"}/applications
desktop_file=$applications_dir/com.example.GMDex.desktop

case "$install_dir" in
  *'\'*|*'"'*|*'$'*|*'`'*|*'%'*|*'
'*)
    printf 'Cannot create a desktop launcher for this home directory: %s\n' "$HOME" >&2
    exit 1
    ;;
esac

install -d "$install_dir" "$applications_dir"
cp -a "$bundle_dir/." "$install_dir/"

cat > "$desktop_file" <<EOF
[Desktop Entry]
Type=Application
Name=GMDex
Exec="$install_dir/GMDex"
Path=$install_dir
Icon=$install_dir/data/app_icon.png
Terminal=false
Categories=Game;
StartupWMClass=com.example.GMDex
EOF

printf 'Installed GMDex to %s\nLauncher: %s\n' "$install_dir" "$desktop_file"
