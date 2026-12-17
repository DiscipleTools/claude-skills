#!/usr/bin/env bash
# Render a copy of the D.T plugin starter template renamed with a plugin's own
# identifiers, so it can be diffed against that plugin file by file.
#
# Usage:
#   render-template.sh <template-checkout> <out-dir> <slug> <ClassName> <snake_name> <post_type> "<Title>"
#
#   <template-checkout>  git checkout of DiscipleTools/disciple-tools-plugin-starter-template
#                        (left untouched; files are copied out of it)
#   <out-dir>            where to write the renamed copy (must not exist)
#   <slug>               plugin slug / main file name without .php, e.g. disciple-tools-webform
#   <ClassName>          main class, e.g. Disciple_Tools_Webform
#   <snake_name>         snake-case prefix, e.g. disciple_tools_webform
#   <post_type>          the plugin's post type key, or the literal "-" to leave starter_post_type alone
#   <Title>              human title as in "Disciple.Tools - <Title>", e.g. "Webform"
#
# Mirrors the template's .rename.sh, in the same order.
set -euo pipefail

if [ "$#" -ne 7 ]; then
    sed -n '2,20p' "$0" >&2
    exit 2
fi

template=$1 out=$2 slug=$3 class=$4 snake=$5 post_type=$6 title=$7

if [ -e "$out" ]; then
    echo "error: $out already exists" >&2
    exit 1
fi

mkdir -p "$out"
# Copy the tracked files only (no .git, vendor, editor files).
git -C "$template" archive HEAD | tar -x -C "$out"
rm -f "$out/.rename.sh"

export SLUG="$slug" CLASS="$class" SNAKE="$snake" PTYPE="$post_type" TITLE="$title"

# Only rewrite text files; perl's -T test skips binaries (images, .mo).
find "$out" -type f -print0 | while IFS= read -r -d '' f; do
    perl -e 'exit( -T $ARGV[0] ? 0 : 1 )' "$f" || continue
    perl -pi -e '
        s/Disciple_Tools_Plugin_Starter_Template/$ENV{CLASS}/g;
        s/disciple_tools_plugin_starter_template/$ENV{SNAKE}/g;
        s/disciple-tools-plugin-starter-template/$ENV{SLUG}/g;
        s/starter_post_type/$ENV{PTYPE}/g if $ENV{PTYPE} ne "-";
        s/Plugin Starter Template/$ENV{TITLE}/g;
    ' "$f"
done

# Rename files whose names carry the slug (main file, language files).
find "$out" -depth -name '*disciple-tools-plugin-starter-template*' -print0 |
    while IFS= read -r -d '' f; do
        dir=$(dirname "$f")
        base=$(basename "$f")
        mv "$f" "$dir/${base//disciple-tools-plugin-starter-template/$slug}"
    done

echo "Rendered template at $out (template $(git -C "$template" rev-parse --short HEAD))"
