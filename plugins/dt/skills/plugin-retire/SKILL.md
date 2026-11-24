---
name: plugin-retire
description: Retire a deprecated Disciple.Tools plugin whose features moved into the theme (or another plugin). Checks whether the latest release already disables it, ships a final release that loads nothing if not, replaces the README with a deprecation notice, archives the GitHub repo, and cleans up the local clone. Use when asked to deprecate, retire, sunset, disable or archive a D.T plugin. Invoke with /dt:plugin-retire <plugin folder name or GitHub repo>.
user-invocable: true
---

Retire a D.T plugin so sites that still have it installed stop running its code, and the repo says plainly that it's deprecated. Existing installs keep polling `version-control.json` on the default branch, so the final release must still carry the update checker. That is how those sites receive the disabled version.

Reference retirements (read their commits for the exact diff):
- `disciple-tools-storage` 1.5.0: commits `58d0e6b` (disable) and `d48c46a` (release).
- `disciple-tools-people-groups` 0.3.0: commit `3a68432`. It disables the plugin and bumps the version in one commit. Repo archived.

Paths below use `<wp-root>` for the WordPress install the user develops in (the folder with `wp-config.php`, at or above the current directory) and `<theme>` for its `wp-content/themes/disciple-tools-theme` checkout. If the current directory isn't inside a WordPress install, ask the user where their D.T dev site is.

## Steps

1. **Resolve the repo.** Use `DiscipleTools/<slug>` from the argument, or `git remote get-url origin` of an existing checkout. Run `gh repo view <repo> --json isArchived,defaultBranchRef,latestRelease,viewerPermission`. If it's already archived, stop and tell the user, because an archived repo is read-only. Archiving needs `ADMIN`; releasing needs at least `WRITE`. If `viewerPermission` is lower, stop and tell the user who can do it.

2. **Confirm what replaced it.** Find the theme module or plugin that now owns the feature. Get the first theme release that has it with `git log --grep` / `git tag --contains <commit> --sort=v:refname` in `<theme>` (if there's no theme checkout, clone `DiscipleTools/disciple-tools-theme` into the scratchpad). The README needs this version. If you can't find a replacement, ask the user what superseded the plugin before going further.

3. **Get a checkout.** If `<wp-root>/wp-content/plugins/<slug>` exists, use it. Check that `git status` is clean and the branch is the default branch. Otherwise clone into `<wp-root>/wp-content/plugins/<slug>` and remember that you cloned it (step 12).

4. **Check whether the latest release already disables it.** Run `git diff <latest-tag> <default-branch> --stat`, then read the main `<slug>.php` at the latest tag. The plugin is disabled when every top-level registration that loads features is commented out. Usually that means:
   - `add_action( 'after_setup_theme', '<bootstrap fn>' ... )`
   - `add_filter( 'dt_plugins', ... )`
   - any other top-level `add_action` / `add_filter` / `require` that pulls in feature code (REST routes, cron, magic links, admin menus)

   These stay active:
   - the `plugins_loaded` update-checker block
   - activation/deactivation hooks
   - the dismissible-notice helpers

   If the latest release already does this, skip to step 7. Don't cut a new release just to bump the number. The release workflow only runs on a tag push, so no tag is needed for a README-only change.

5. **Disable the plugin** in the main file (only that file):
   - `Plugin Name:` gets the prefix `DEPRECATED - `, and `Description:` becomes `DELETE ME - I'm a deprecated plugin`.
   - Comment out the registrations listed in step 4 with `//` line comments. Leave the rest of the file as it is.
   - Check for fatal collisions. Anything the main file still declares unconditionally (classes, functions) must not also exist in the theme: `grep -rn "class <Name>\b\|function <name>\b" <theme> --include='*.php'`. Wrap a colliding function in `if ( ! function_exists() )`, or comment out a colliding class.
   - In `version-control.json`, set `upgrade_notice` and `sections.description` to a short deprecation line: what replaced it, from which theme version, and "Deactivate and delete this plugin." WordPress shows these in the update details.
   - Run `php -l <slug>.php` and the plugin's PHPCS (`./test/test_phpcs.sh` or `vendor/bin/phpcs`, after `composer install` if needed).

6. **Smoke-test on the dev site.** Get a working `wp` command (see **WP-CLI** below). Then:
   ```bash
   wp core is-installed --network && wp site list --field=url   # multisite only
   wp --url=<site> plugin list --name=<slug> --fields=name,status
   wp config get WP_DEBUG_LOG
   ```
   Record the current status. If `WP_DEBUG_LOG` is `true` the log is `<wp-root>/wp-content/debug.log`; if it holds a path, use that; if it's off, tell the user and rely on command output. Note the log's line count (`wc -l`). Then:
   1. Activate on one site running the D.T theme (a D.T subsite on multisite), unless it's already active or `active-network`.
   2. Confirm the plugin doesn't register itself: run `wp --url=<site> eval 'print_r( array_keys( apply_filters( "dt_plugins", [] ) ) );'`, check for the plugin's main class or post-type fields as relevant, and look for new lines in the debug log.
   3. Put the plugin back in the status you recorded.

7. **Rewrite the README** as a deprecation notice. Keep it short:
   - A `# <Title> (Deprecated)` heading.
   - A blockquote saying it's deprecated and unmaintained, what replaced it, from which theme version, and to deactivate and delete it.
   - One short paragraph on where the feature lives now.
   - One line saying the final release loads nothing, so it doesn't conflict.

   Check every admin path or setting name in the code before writing it (menu labels come from `add_menu_page` / `add_submenu_page`, field labels from the tab template). Drop the old screenshots and build badge.

8. **Run other checks.** Report anything you find, but don't change it:
   - Is the plugin still in the theme's Extensions feed? `curl -s https://disciple.tools/wp-content/themes/disciple-tools-public-site/plugin-feed.php` and search for the slug. That feed is managed on the disciple.tools site.
   - Does the developer or user documentation mention it? `gh search code "<slug>" --repo DiscipleTools/Documentation --repo DiscipleTools/disciple-tools-documentation` (or `grep -rln "<slug>"` in local checkouts of those repos).

9. **Confirm with the user once** before anything outward-facing. List:
   - the commits that will be pushed
   - whether a release/tag will be cut, and its version
   - that the repo will be archived (read-only) at the end

   Invoking this skill covers committing, but pushing and archiving wait for this confirmation.

10. **Commit and ship**, in this order. Every push must happen before archiving.
    1. If step 5 ran, commit the main file and `version-control.json` changes as `Disable plugin: <feature> is now in <replacement>`. Commit the README as `Mark plugin as deprecated in README`. No Co-Authored-By lines.
    2. If step 5 ran, cut the release with the `plugin-release` skill from this plugin (`/dt:plugin-release`) steps 1–8, as a minor bump. The release notes are just:
       ```
       Deprecation release. <Feature> is part of the Disciple.Tools theme as of <version>. This version loads nothing; deactivate and delete it.


       **Full Changelog**: https://github.com/<repo>/compare/<previous-tag>...<version>
       ```
       Confirm the release has the `<slug>.zip` asset (`gh release view <version> -R <repo> --json assets`). Sites download that zip from `releases/latest/download/`.
    3. Otherwise, just `git push origin <default-branch>`.

11. **Archive:** `gh repo archive <repo> --yes`, then confirm `gh repo view <repo> --json isArchived`. GitHub stops serving Dependabot alerts for archived repos. Alerts on `require-dev` composer packages never affected installed sites anyway, because release zips don't include `vendor/` or `composer.lock`.

12. **Clean up.** If you cloned the repo in step 3, check `git status -sb` shows nothing unpushed, then delete `<wp-root>/wp-content/plugins/<slug>`. Leave a checkout that already existed in place, and mention it.

13. **Report:** whether a release was cut (with its URL), the README commit, that the repo is archived, and anything from step 8 that needs doing on the disciple.tools site or in the docs.

## WP-CLI

Use the first of these that works, and check it with `wp core version`:

1. `wp` on PATH, run from `<wp-root>` (or with `--path=<wp-root>`).
2. A [Local](https://localwp.com) site on macOS or Linux: run `scripts/make-wpenv.sh <wp-root> <scratchpad>/wpenv.sh` from the `plugin-review` skill's folder (a sibling of this skill's folder), then `. <scratchpad>/wpenv.sh`. It reads Local's site config and defines `wp` for that site.
3. Otherwise ask the user how they run WP-CLI for this site (for example `ddev wp`, `lando wp`, `npx wp-env run cli wp`) and use that in place of `wp`.
