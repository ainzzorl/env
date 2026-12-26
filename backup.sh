# Add to crontab:
# 0 12 * * * /Users/lacungus/env/backup.sh >> /Users/lacungus/env/log/backup.log 2>&1

echo "Starting backup"
date

datestr=$(date '+%Y-%m-%d-%H-%M-%S')

icloud_backups="$HOME/Library/Mobile Documents/com~apple~CloudDocs/backups"
proton_root=$(ls -d "$HOME"/Library/CloudStorage/ProtonDrive-*-folder 2>/dev/null | head -n 1)
proton_backups="$proton_root/backups"

# backup <src> <subdir> <dest filename>
backup() {
  local src="$1" subdir="$2" name="$3"

  local dest_icloud="$icloud_backups/$subdir/$name"
  echo "Copying '$src' to '$dest_icloud'"
  cp "$src" "$dest_icloud"

  if [ -n "$proton_root" ]; then
    local dest_proton="$proton_backups/$subdir/$name"
    echo "Copying '$src' to '$dest_proton'"
    mkdir -p "$proton_backups/$subdir"
    cp "$src" "$dest_proton"
  else
    echo "Proton Drive folder not found, skipping Proton backup"
  fi
}

backup "$proton_root/lac.kdbx" keepass "lac-$datestr.kdbx"
backup "$HOME/opt/hvcm/hvcm.sqlite" hvcm "hvcm-$datestr.sqlite"

echo "Done"
