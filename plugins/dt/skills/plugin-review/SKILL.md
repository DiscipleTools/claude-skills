---
name: plugin-review
description: Security-review a Disciple.Tools plugin end to end. Makes sure the plugin is on a security branch, runs independent reviews on different models (two Claude models, plus Codex CLI when it's installed), merges them into one report, checks disagreements against the theme and WordPress core, presents the findings, then confirms and fixes them on a local dev site one issue at a time with a commit after each. Use when asked to review, audit or security-check a D.T plugin. Invoke with /dt:plugin-review <plugin folder name or path>.
user-invocable: true
---

# D.T plugin security review

Goal: protect contact PII and the people it represents. Correct, reachable, verified findings beat a long list.

Supporting files in this skill's folder:
- `brief-template.md`: the brief every reviewer gets (D.T security architecture, false-positive traps, method, report format).
- `report-template.md`: shape of the combined `FINAL-REPORT.md`.
- `scripts/make-wpenv.sh <wp-root or Local domain> <out>`: writes a sourceable WP-CLI/PHP/MySQL environment for a [Local](https://localwp.com) site (macOS or Linux) from Local's `sites.json`.
- `scripts/catcher.py <port> <log>`: local HTTP request catcher for testing outbound calls.

For deeper D.T security background, the `security-review` skill in this plugin (`/dt:security-review`) has the full playbook. Keep the architecture section of `brief-template.md` in step with it.

## 0. Inputs and defaults

- **Plugin:** the argument (folder name under `wp-content/plugins/` or a path). If missing, ask.
- **Site:** `<wp-root>` is the WordPress install that holds the plugin (the folder with `wp-config.php` above the plugin folder). The theme is `<wp-root>/wp-content/themes/disciple-tools-theme`; if it's missing, ask where the theme checkout is. If the plugin exists in more than one install, say which one you're working in; fixes only land in that checkout.
- **Credentials:** for live testing, ask the user for an administrator (super admin on multisite) login on the dev site. Don't write passwords into the plugin repo or the report.
- **Output folder:** `<wp-root>/security-review/<plugin>-<YYYY-MM-DD>/`, outside the plugin repo so it never gets committed.

## 1. Make sure the plugin is on a security branch

From inside the plugin repo:

1. `git status --short`. If there are uncommitted changes other than `.DS_Store`, stop and ask what to do with them.
2. `git fetch origin`, then find the default branch: `git symbolic-ref refs/remotes/origin/HEAD` (D.T plugins are usually `master`, some use `main` or `develop`).
3. List existing security branches: `git branch --list 'security-*'`. For each, show the commits not on `origin/<default>` and whether it was pushed (`git branch -r --contains`).
4. Decide:
   - Already on a `security-*` branch → stay on it, and tell the user which fixes it already holds.
   - An unpushed `security-*` branch exists but isn't checked out → ask whether to continue on it or start a new one.
   - Otherwise → `git checkout -b security-<YYYY-MM-DD> origin/<default>`.
5. Record the plugin branch and HEAD commit, plus the theme's branch and commit, for the brief and the report.

## 2. Research with different models

1. **Fill the brief.** Copy `brief-template.md` to `<output>/brief.md` and fill in the placeholders. For `{{PLUGIN_ANGLES}}`, skim the main plugin file and folder list and write 4–8 angles specific to what the plugin does, for example: LLM calls (prompt injection, PII sent to providers, API key exposure, SSRF, model output used in queries or HTML, cost abuse), email or SMS sending (header injection, open relay), webhooks and integrations (signature checks, SSRF), payments, file imports, or public forms (spam, enumeration).
2. **Check Codex.** If `codex` is on PATH, ask the user once whether to include a Codex reviewer: it sends the code it reads to OpenAI. If it isn't installed or the user declines, run the two Claude reviewers only and say so in the report.
3. **Launch all reviewers in the same message, in the background.**
   - Agent `general-purpose`, `model: "opus"`, name `review-opus`: "You are one of several independent security reviewers… read the brief at `<output>/brief.md`… write your report to `<output>/review-opus.md`… read every PHP and JS file the plugin owns, trace each entry point to its sink, verify each finding against the theme code."
   - The same prompt with `model: "fable"`, name `review-fable`, writing to `<output>/review-fable.md`. If that model isn't available to the user, use `model: "sonnet"` and name it `review-sonnet`.
   - Codex CLI (if included), run with Bash in the background:
     1. `codex login status`. If it says "Not logged in", tell the user to run `! codex login` and wait.
     2. `codex debug models` lists the catalog. Use the model whose description says it is the most capable for complex coding, and set effort explicitly to `xhigh`. The configured default may be a "fast" model, and the default effort has been "none".
     3. Run:
        ```bash
        codex exec -s read-only --skip-git-repo-check --color never \
          -m <model> -c model_reasoning_effort='"xhigh"' \
          -C <wp-root> -o <output>/review-codex.md \
          "<same reviewer prompt; add: your sandbox is read-only, so make your final message the complete report>" \
          < <output>/brief.md > <output>/codex.log 2>&1
        ```
     4. Right after it starts, check the `model:` and `reasoning effort:` lines at the top of `codex.log`, and check there are no `401` errors.
   - The Agent tool only offers the `sonnet`/`opus`/`haiku`/`fable` aliases, each mapping to the current model of that family. If the user asks for a specific older model version, say it can't be selected and offer an alternative.
4. **While they run,** don't start the same review yourself. You can prepare section 4's environment if the user has already asked for live testing.

## 3. Merge and present the findings

1. Read all the reports in full.
2. Merge them into a ledger L1…Ln, ordered by severity. For each finding, record who found it and each reviewer's rating. Use one consolidated severity, judged as reachability × blast radius with the brief's false-positive traps applied. Codex tends to rate one or two levels higher than the others.
3. **Verify it yourself before keeping it** if only one reviewer reported a finding, or if one reviewer refuted what another reported. Read the plugin, theme and WordPress core code involved, cite `file:line`, and record the outcome.
4. Findings whose root cause is in the theme: mark the Repo column `theme`. Ask whether to write them up for the theme maintainers in `<output>/theme-<slug>.md`. Per the theme's `SECURITY.md`, vulnerabilities are reported by email to the D.T team, never as public GitHub issues or PRs. Don't fix theme code in this skill unless the user says so.
5. Write `<output>/FINAL-REPORT.md` from `report-template.md`, and keep the raw reports and `brief.md` beside it.
6. **Present the findings to the user:**
   - one line on whether any anonymous or multiplier bypass exists;
   - a table: # | finding | severity | found by;
   - where the reviewers disagreed, and how it was settled;
   - which findings are quick and safe, and which need a decision from the user first.

   Ask only the decisions that are genuinely the user's (policy choices, behavior changes, theme write-ups). Never ask which finding to start with: the work goes in ledger (severity) order. Never ask how to group commits (see section 5). Don't start fixing before the user says go.

## 4. Live verification (local dev site)

Get a working `wp` for `<wp-root>` once per session, using the first of these that works (check with `wp core version`):

1. `wp` on PATH: `wp --path=<wp-root> core version`.
2. A Local site (macOS or Linux):
   ```bash
   <this skill's folder>/scripts/make-wpenv.sh <wp-root> <scratchpad>/wpenv.sh
   . <scratchpad>/wpenv.sh   # then: wp --url=<site-url>/<subsite>/ ...
   ```
3. Otherwise ask the user how they run WP-CLI for this site (for example `ddev wp`, `lando wp`, `npx wp-env run cli wp`) and use that in place of `wp`.

Get the site URL with `wp option get siteurl`.

1. **Test site.** On multisite (`wp core is-installed --network` exits 0), use a throwaway subsite. If D.T isn't active on the main site, `/wp-json/` answers unauthenticated and lists no D.T namespaces. Create one:
   ```bash
   wp site create --slug=<short>-test --title="<Plugin> Security Test"
   wp --url=<subsite> theme activate disciple-tools-theme
   wp --url=<subsite> plugin activate <plugin>
   ```
   On a single site, ask the user before seeding test users and records on it.
   Confirm the auth wall: an unauthenticated `curl <subsite>/wp-json/` returns 401 `rest_cannot_access`.
2. **Test users.** Multisite logins may only contain lowercase letters and digits, and must be at least 4 characters. Create a `multiplier` (the realistic attacker), plus whatever roles the findings need (e.g. a sub-site `dt_admin`). Use throwaway passwords and keep them out of the repo.
3. **Records.** Seed them with `wp eval-file` running `DT_Posts::create_post( …, false, false )` as user 1. Include records shared with the attacker and records not shared with them, so every test has a control.
4. **Auth.** Get a token per user with `POST <subsite>/wp-json/jwt-auth/v1/token`. Routes registered inside `disciple_tools_loaded` behind a capability check can 404 for JWT requests; that's a test artifact, so retry with a cookie and nonce.
5. **Differential tests.**
   - Compare what the user may see (`/dt-posts/v2/<type>`, `/dt-posts/v2/<type>/<id>`) with what the suspect endpoint returns.
   - For magic links, read `parts` from the app page's inline JS and call the routes with no auth header.
6. **Outbound calls.** Run `scripts/catcher.py` in the background on `127.0.0.1:<port>` (with `python3 -I`). Point the endpoints under test at it, and record headers and bodies.
7. **Never send fake keys or test data to a real provider.** Point every endpoint at a local catcher, using a second catcher when you need a "legitimate" endpoint.
8. Record the **before** result for each finding: the exact request and what came back.
9. Stop every server you started when you're done with it, and check with `lsof -nP -iTCP:<port> -sTCP:LISTEN`.

## 5. Work through the issues: one commit per issue or group

For each issue, in ledger order (L1, L2, …):

1. **Propose.** Explain the issue, the proposed fix, and any behavior change or policy choice. When there's a real trade-off (for example blocking `http://` endpoints breaks self-hosted models), say so. If the user said go ahead without choosing, use the safer default and say which you picked.
2. **Edit.**
   - Make minimal edits on the security branch.
   - Don't touch unrelated code or remove comments.
   - Comments describe the code as it is now, in one line, and only when they're needed.
   - User-facing strings use the plugin's text domain.
3. **Check.**
   - `php -l` on each changed PHP file.
   - `vendor/bin/phpcs <files>`. If it fails, check whether the error already exists: `git show HEAD:<file> | php vendor/bin/phpcs --stdin-path=<file> -`. Fix only errors your change introduced, and mention the pre-existing ones.
   - `node --check` on changed JS files.
   - In zsh, pass file lists as arrays (`F=(a b); cmd "${F[@]}"`); `$F` doesn't word-split.
4. **Re-test.** Re-run the same live test for the **after** result, and also check that the feature still works for its legitimate use. Any temporary fixture (for example an mu-plugin enabling a filter or adding a test field) is deleted right after.
5. **Commit that issue (or group) alone.**
   - Stage only the files for this fix.
   - The message is lowercase and imperative, under 72 characters, with the finding number in it (e.g. `limit ai list app link to contacts and its fields (L3)`).
   - No `Co-Authored-By` line. Don't push.
   - Invoking this skill is the user's go-ahead for one commit per issue. Still never commit anything outside the plugin repo or unrelated to the issue.
6. **Update the report.** In `FINAL-REPORT.md`, set the ledger Status to `Fixed <short-sha>`, and add a fix-log row with what changed and the before/after result.
7. **Tell the user** in two or three lines what changed, the re-test result and the commit SHA, then move to the next issue.

When several issues touch the same handlers or share one fix, combine them into one commit without asking. Name every finding number in the message (e.g. `scope my contacts writes and user lookup (L1, L2, L8)`), and tell the user which ones were grouped.

## 6. Finish

- Update `FINAL-REPORT.md`:
  - header **Status** line: fixed, in which commits, pushed or not;
  - the bottom-line statuses;
  - live checks still to do;
  - a list of the test data left on the site.
- Ask before cleaning up. Cleanup means deleting the test subsite (`wp site delete --slug=<slug> --yes`) and the test users. It also means resetting any network options you set (`wp site option delete|update …`) to the values recorded before the test. Then check nothing is left.
- Never push or open a PR unless asked. If asked, base it on the repo's default branch, and keep the public description measured: describe the hardening by area, not as exploit steps.

## Gotchas from past runs

- **Codex:**
  - Check its model, effort and login every time.
  - With a read-only sandbox it can't write files, so use `-o`.
  - It sends the code it reads to OpenAI, so only run it after the user agrees (section 2).
- **Plugin settings:** `DT_Posts::get_post` returns unregistered postmeta keys verbatim, and the theme mirrors user magic-link keys into contact meta. Check what secrets end up readable through record responses.
- **Magic-link verifier:** it compares `(int)` ids. A handler that passes the raw `parts.post_id` to `wp_set_current_user()` can load the user whose *login* is that string.
- **Multisite settings:** settings that fall back to network values one key at a time can pair a site-chosen endpoint with a network secret.
- **`wp_http_validate_url`:** in WP 7.1 it blocks link-local, CGNAT and test ranges, but older versions don't. It also allows the site's own host whatever IP that resolves to. Add a resolved-IP `FILTER_FLAG_NO_PRIV_RANGE | FILTER_FLAG_NO_RES_RANGE` check.
- **Inline scripts:** `json_encode` inside `<script>` is safe by default, since `/` is escaped.
- **CLI test data:** seeded records and comments added through WP-CLI with permission checks off still show up in later tests. Use fresh records for each control where it matters.
