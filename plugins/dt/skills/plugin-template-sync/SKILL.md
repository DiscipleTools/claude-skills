---
name: plugin-template-sync
description: Compare a Disciple.Tools plugin against the current plugin starter template (DiscipleTools/disciple-tools-plugin-starter-template), find the template updates the plugin is missing (CI workflows, PHPCS/WPCS and composer versions, release workflow, update checker, plugin bootstrap and registration, security and API fixes in shared modules), present them with a recommendation for each, ask which to apply, then apply the chosen ones on a branch, one commit each. Use when asked to update, sync, modernize or bring a D.T plugin up to date with the starter template, or to check how far a plugin has drifted from it. Invoke with /dt:plugin-template-sync [plugin folder name].
user-invocable: true
---

Bring a D.T plugin up to date with the plugin starter template without undoing the plugin's own work. Every D.T plugin started as a renamed copy of the template, at some point in the template's history. Since then the template has picked up fixes (CI, coding standards, the update checker, security fixes in example code) that the plugin may never have received.

The job has two phases with a hard stop between them:

1. **Find and recommend.** Read only. Don't change the plugin.
2. **Apply** only what the user picks.

Paths below use `<plugin>` for the plugin checkout and `<scratch>` for the session's scratchpad (or a temp dir if there is none).

## What counts as a template update

The template has two kinds of content, and they are handled differently.

- **Boilerplate**, which every plugin keeps and should track the template:
  - `.github/workflows/*.yml`
  - `composer.json`, `phpcs.xml`, `.gitignore`, `.editorconfig`
  - `test/*.sh`, `phpunit.xml.dist`, `test/*.php`
  - `SECURITY.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`
  - the framework parts of the main `<slug>.php`: the bootstrap function and its required-theme-version check, the `dt_plugins` registration, the singleton plumbing, activation/deactivation hooks, the admin-notice and `dt_hook_ajax_notice_handler` helpers, and the `plugins_loaded` update-checker block
  - `version-control.json` *structure* (keys, URL shapes), never its values
- **Example modules**, which plugins delete or rewrite: `admin/`, `charts/`, `magic-link/`, `post-type/`, `rest-api/`, `site-link/`, `tile/`, `workflows/`, `languages/`, the README. Here an update is a candidate only when the plugin **still has that module** and the template change is a **pattern fix** that applies to the plugin's own version of the code. Examples: a missing `permission_callback`, a sanitization or escaping fix, a renamed or deprecated theme API, the plugin's text domain, an asset that has to be allowed on magic link pages. New example features (a new magic link type, a new chart) are not updates. Mention them in one line at the end at most.

Never re-add a module or file the plugin removed. Never replace a plugin's customized logic with the template's.

## Phase 1: find and recommend

1. **Find the plugin.** Use the argument (a folder under `wp-content/plugins/`, or a path), or the current directory. The plugin's main file is `<slug>.php` in its root, with a `Plugin Name:` header. If that's unclear, ask. Run `git status`; if the tree isn't clean, tell the user and stop until it is, because phase 2 commits.

2. **Get the current template.** If there's a checkout of `disciple-tools-plugin-starter-template` (a sibling plugin folder, or one the user names), `git fetch origin` it and use `origin/master` (`git worktree add <scratch>/template-src origin/master`, so their checkout isn't touched). Otherwise:
   ```bash
   git clone https://github.com/DiscipleTools/disciple-tools-plugin-starter-template.git <scratch>/template-src
   ```
   Keep the full history. Phase 1 step 5 needs it.

3. **Read the plugin's identifiers** from its main file. These are the values the template's `.rename.sh` replaced:

   | Template | Plugin value comes from |
   |---|---|
   | `disciple-tools-plugin-starter-template` | the main file name / `Text Domain:` header |
   | `Disciple_Tools_Plugin_Starter_Template` | the singleton class (the one with `public static function instance()`) |
   | `disciple_tools_plugin_starter_template` | the function hooked on `after_setup_theme` |
   | `starter_post_type` | the post type the plugin registers in `post-type/`, if any; else `-` |
   | `Plugin Starter Template` | the `Plugin Name:` header after `Disciple.Tools - ` |

   Some plugins renamed by hand and are inconsistent. Use whatever the plugin actually uses for each.

4. **Render the template under the plugin's names**, so diffs show real differences rather than renames:
   ```bash
   bash <this skill's folder>/scripts/render-template.sh <scratch>/template-src <scratch>/template-rendered \
     <slug> <ClassName> <snake_name> <post_type or -> "<Title>"
   ```

5. **Lens A: template history.** Estimate where the plugin forked: the date of the plugin's first commit (`git -C <plugin> log --reverse --format=%ad --date=short | head -1`). If the first commit looks like an import of an older plugin, ask the user. List the template commits after that date:
   ```bash
   git -C <scratch>/template-src log --date=short --format='%h %ad %s' --since=<date> --no-merges
   ```
   For each commit, read `git show <hash>` and decide whether the plugin has it: look for the changed lines, in renamed form, in the plugin. Mark each commit as one of:
   - **applied**: already in the plugin
   - **missing**: not there, and the file or module is still in the plugin
   - **n/a**: the plugin removed that module, or the commit only adds a new example feature
   - **superseded**: a later template commit replaces it (fold it into the later one)

6. **Lens B: current state of the boilerplate.** This catches drift older than the fork date, and plugins that forked from a stale copy. For each boilerplate file in the list above, `diff -u <scratch>/template-rendered/<file> <plugin>/<file>`. For the main `<slug>.php`, compare only the framework parts named above, not the plugin's `__construct` require list or its own methods. Things to check every time:
   - **CI** (`ci.yml`): PHP matrix versions, `actions/checkout` and `setup-php` versions, triggers on `pull_request`, and the same test steps as the template.
   - **Release** (`release.yml`): the template's current publish method (`gh release create`, not the archived `actions/create-release` and `upload-release-asset`), `permissions: contents: write`, and the tag pattern. **The `cp -r` line lists the template's folders. The plugin's version must list the plugin's own folders and files.** Check every path in the plugin's current line still exists, and that every runtime folder in the plugin (anything the main file `require`s, plus `languages/`, assets and `vendor/` if the plugin ships Composer runtime deps) is included. A wrong list ships a broken zip to every site.
   - **Translations** (`translations.yml`), if the plugin has one.
   - **Coding standards**: `composer.json` versions of `squizlabs/php_codesniffer`, `wp-coding-standards/wpcs` and `dealerdirect/phpcodesniffer-composer-installer`, `allow-plugins`, and the `phpcs.xml` exclusions that go with WPCS 3. Keep the plugin's own extra exclusions and `exclude-pattern`s.
   - **Update checker**: the `plugins_loaded` block is uncommented, uses the class name and the `version-control.json` URL the template now uses, and points at the plugin's own repo and branch. If it's commented out in the plugin and the plugin has a `version-control.json` and releases, recommend turning it on.
   - **Plugin registration**: the `dt_plugins` filter exists and uses the plugin's slug as the key.
   - **Required theme version**: the plugin's floor is not lower than the template's. Don't recommend raising it just to match; only raise it when the plugin uses something from a newer theme.
   - **Headers**: `Text Domain`, `Domain Path`, `Requires PHP` / `Tested up to`, if the template's differ.

7. **Turn the findings into a list of updates.** Merge lens A and lens B into one list, one entry per change a reviewer would want as its own commit. For example, "Upgrade to WPCS 3.4 and PHPCS 3.13" covers `composer.json` and `phpcs.xml` together. Give each entry:
   - a number
   - a short title
   - what changes, in one line, naming the files
   - why: the template commit(s) it comes from, or the problem it fixes
   - a recommendation:
     - **Recommended**: security fixes, broken or deprecated CI or release steps, dependency advisories, update-checker fixes, missing `dt_plugins` registration, text-domain fixes
     - **Optional**: version bumps with no current problem, consistency changes, header updates
     - **Not recommended**: say why. For example, the change conflicts with something the plugin does on purpose, or it would undo a plugin customization.
   - the risk, if there is any. For example, "new PHPCS rules may report existing code" or "changes the release zip".

   Before you call anything Recommended, check it against the plugin. Read the code the change touches. A difference that is the plugin's intentional choice isn't an update.

8. **Present and ask.** Show a table in this format:

   | # | Update | Files | Why | Recommendation |
   |---|---|---|---|---|

   Show the Recommended rows first, then the Optional ones. List the Not-recommended rows after the table with a reason each. Add one line with the template commit the comparison used (`git -C <scratch>/template-src rev-parse --short HEAD`), and one line listing new template example features the user might want, if any.

   Then ask which to apply, with **AskUserQuestion** if available:
   - **Apply the recommended set (Recommended)**: list their numbers in the description
   - **Apply all, recommended and optional**
   - **Pick by number** (the user writes numbers in the free-text answer)
   - **Nothing for now**

   Without AskUserQuestion, ask the same in plain text and wait. If nothing is missing, say so, give the template commit you compared against, and stop.

## Phase 2: apply

9. **Branch.** From the plugin's default branch, up to date with `origin`, create `starter-template-sync` (`git switch -c starter-template-sync --no-track`). If that name exists, add the date.

10. **Apply one update per commit**, in the table's order. For each:
    - Edit the plugin's files by hand to match the rendered template. Don't copy whole files over unless the plugin's copy has no changes of its own, which you can tell from the lens B diff. Keep the plugin's names, paths, folder lists and extra settings.
    - Commit with the update's title as the subject and one body line naming the template commit(s), e.g. `From starter template 665917b, e9148aa.`, followed by the Co-Authored-By trailer this session uses.

11. **Verify** after all commits:
    - `php -l` on every changed PHP file (or `./test/test_for_syntax_errors.sh` if present).
    - `composer install` if `composer.json` changed, then `./test/test_phpcs.sh` (or `vendor/bin/phpcs`). A new standard may report problems in code the sync didn't touch. Don't fix those silently. List them, and offer to fix them in a separate commit or leave them for later. If CI would fail on them, say so.
    - If `release.yml` changed, run its build step in `<scratch>/release-check` against a copy of the plugin (`git -C <plugin> archive HEAD | tar -x -C <scratch>/release-check`), and confirm the `cp` and `zip` commands succeed and the zip contains every runtime folder.
    - If a workflow file changed and `actionlint` is installed, run it.
    - If the main file's bootstrap, registration or update-checker changed and the user has a local D.T site with WP-CLI, offer to activate the plugin there and check for errors (`wp plugin activate <slug>`, then the debug log). Use the WP-CLI detection from `plugin-retire` (**WP-CLI** section).

12. **Report.**
    - The branch and its commits (`git log --oneline <default-branch>..`).
    - What was verified, and anything that failed or was skipped.
    - The updates the user skipped.

    Then ask whether to push the branch and open a PR. Don't push without that yes. When they agree, push with `git push -u origin starter-template-sync` and open the PR with `gh pr create`. The PR description holds the update table, restricted to the applied rows.

## Notes

- Don't bump the plugin's version or cut a release here. That is `/dt:plugin-release`, after the PR merges.
- `composer.lock` is in the template's `.gitignore`. If the plugin commits one, mention it, but leave it.
- Plugins that bundle `vendor/` at runtime (e.g. a Composer library they ship) need `vendor` in the release `cp` list even though the template doesn't have it, and their `.gitignore` may differ on purpose.
- Template example code is not a security baseline. Fixes that land in an example module still need checking against the plugin's own version of that code, which may already be different or safer.
