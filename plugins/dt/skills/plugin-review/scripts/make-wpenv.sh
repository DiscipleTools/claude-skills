#!/usr/bin/env bash
# Usage: make-wpenv.sh <wp-root path | local-domain> <out-file>
# Writes a sourceable file that puts a Local site's PHP, MySQL and WP-CLI on PATH and defines wp().
# Reads Local's sites.json (macOS or Linux), so it works without "Open site shell" or an ssh-entry script.
set -euo pipefail

TARGET="$1"
OUT="$2"

case "$(uname -s)" in
  Darwin) L="$HOME/Library/Application Support/Local" ;;
  Linux)  L="${XDG_CONFIG_HOME:-$HOME/.config}/Local" ;;
  *) echo "Unsupported OS: use Local's \"Open site shell\" instead." >&2; exit 1 ;;
esac
[ -f "$L/sites.json" ] || { echo "No Local install found at $L" >&2; exit 1; }

if [ -d "$TARGET" ]; then
  TARGET=$(cd "$TARGET" && pwd -P)
fi

INFO=$(python3 -I - "$TARGET" "$L/sites.json" "$L/site-statuses.json" <<'EOF'
import json, os, sys
target, sites_file, status_file = sys.argv[1:4]
sites = json.load(open(sites_file))
statuses = json.load(open(status_file)) if os.path.exists(status_file) else {}
for site_id, site in sites.items():
    path = os.path.realpath(os.path.expanduser(site['path']))
    if site.get('domain') == target or target in (path, os.path.join(path, 'app', 'public')):
        services = site.get('services', {})
        print(site_id, path, site.get('domain', ''), services['php']['version'], services['mysql']['version'], statuses.get(site_id, 'unknown'), sep='\t')
        break
else:
    sys.exit('No Local site matches ' + target)
EOF
)

IFS=$'\t' read -r SITE_ID SITE_PATH DOMAIN PHP_VERSION MYSQL_VERSION STATUS <<< "$INFO"

PHP_BIN=$(ls -d "$L/lightning-services/php-$PHP_VERSION"+*/bin/*/bin | head -1)
MYSQL_BIN=$(ls -d "$L/lightning-services/mysql-$MYSQL_VERSION"+*/bin/*/bin | head -1)

WPCLI=""
for candidate in \
  /Applications/Local.app/Contents/Resources/extraResources/bin/wp-cli/wp-cli.phar \
  "$HOME/Applications/Local.app/Contents/Resources/extraResources/bin/wp-cli/wp-cli.phar" \
  /opt/Local/resources/extraResources/bin/wp-cli/wp-cli.phar; do
  if [ -f "$candidate" ]; then WPCLI="$candidate"; break; fi
done
[ -n "$WPCLI" ] || { echo "Local's wp-cli.phar not found; use Local's \"Open site shell\" instead." >&2; exit 1; }

cat > "$OUT" <<EOF
# Local site $DOMAIN (id $SITE_ID, status at creation: $STATUS)
export PHPRC="$L/run/$SITE_ID/conf/php"
export MYSQL_HOME="$L/run/$SITE_ID/conf/mysql"
export PATH="$PHP_BIN:$MYSQL_BIN:\$PATH"
WPCLI="$WPCLI"
WPROOT="$SITE_PATH/app/public"
wp() { php -d error_reporting=0 "\$WPCLI" --path="\$WPROOT" "\$@"; }
EOF

echo "Wrote $OUT for $DOMAIN (site $SITE_ID, $STATUS, PHP $PHP_VERSION, MySQL $MYSQL_VERSION, root $SITE_PATH/app/public)"
