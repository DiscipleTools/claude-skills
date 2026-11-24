# Security review brief — {{PLUGIN}}

Target plugin: {{PLUGIN_PATH}}
D.T theme (provides the security primitives): {{THEME_PATH}}
WordPress root (core, for checking behavior): {{WP_ROOT}}
Reviewed at: plugin {{PLUGIN_COMMIT}} on `{{PLUGIN_BRANCH}}`, theme {{THEME_COMMIT}}.

Goal: protect contact PII and the people it represents. D.T stores sensitive contact data and precise locations for organizations working with vulnerable people in restrictive regions. Optimize for correct findings (real, reachable, verified from source to sink), not a long list.

## Rules
- Read-only. Do not edit, create, or delete anything in the plugin, theme or WordPress. Do not commit. Do not start servers. Do not send requests to external services.
- Static review only (no live probing). Note where live verification would settle a question.
- Only read files under {{WP_ROOT}}. Don't browse elsewhere.
- Treat `vendor/` and `node_modules/` as third-party: skip them in class sweeps, but include them in the dependency audit (fingerprint versions, judge reachability from the plugin's own usage). Check whether `vendor/` actually ships in the release (`.github/workflows/release.yml`, `.gitignore`).
- Work out which files the plugin actually loads (follow the `require`/`include` graph from the main plugin file). Code that is never loaded is not reachable today: report it once as dead code, don't rate its bugs as live.
- Adversarially check every candidate yourself before reporting it: try to refute it with the architecture facts below. Drop or down-rate what you can't build a concrete, reachable exploit for.

## D.T security architecture (most false positives come from not knowing this)

### A. Global REST auth wall
`disciple-tools-theme/dt-core/configuration/restrict-rest-api.php` hooks `rest_authentication_errors => dt_dra_only_allow_logged_in_rest_access` unconditionally. It rejects every unauthenticated REST request with 401 EXCEPT:
- paths containing `/dt-public/`
- `wp-json/jwt-auth/v1/token` and `/token/validate`
- paths in the `dt_api_whitelist` option (empty by default)
- anything approved by the `dt_allow_rest_access` filter (login routes and magic-link app roots add themselves)
- requests bearing a valid site-link transfer token in `Authorization`
So a plugin's anonymous surface is ONLY: routes under `/dt-public/`, its magic-link app routes, and anything it adds to `dt_allow_rest_access` / `dt_api_whitelist`. Everything else needs a logged-in user. admin-ajax `wp_ajax_nopriv_*`, `admin_post_nopriv_*`, `template_redirect`/`init` handlers and front-end pages are NOT covered by this wall — check them separately.

### B. `__return_true` + model-layer auth is normal
Routes usually register `permission_callback => '__return_true'` and authorize inside the handler via `DT_Posts` (theme `dt-posts/posts.php`): `can_access($post_type)`, `can_view($post_type,$id)`, `can_update`, `can_create`, `can_delete`. `__return_true` alone is NOT a finding. A route IS vulnerable when:
1. its handler never calls a model gate (reads/writes contact data with only a logged-in check), OR
2. it calls `DT_Posts::get_post(..., false)` / `update_post(..., false)` / `list_posts(..., false)` / `get_post_comments(..., false)` / `add_post_comment(..., false)` on attacker-reachable input, OR
3. it queries `wp_posts` / `postmeta` / `dt_activity_log` / `dt_share` / comments directly, bypassing the viewable-records filter, OR
4. the gate itself is flawed (wrong cap, type juggling, anonymous edge case).

### C. Roles
- `multiplier`: default low-privilege field worker (`access_contacts` + `create_contacts`, NOT `view_any_*`, `dt_all_access_*`, `list_users`, `manage_dt`). Sees only records assigned/shared to them. This is the realistic attacker. Most real findings are "a multiplier can see/do more than they should."
- `dispatcher` / `strategist` / `dt_admin`: broader caps. On multisite, a sub-site `dt_admin` or administrator is NOT a network/infrastructure admin: anything that lets them reach network secrets, other sites, or internal services crosses a boundary.
- anonymous: blocked by the wall except the surfaces in A.
- Registration is off by default.

### D. Magic links (crown-jewel surface)
Base classes `DT_Magic_URL` / `DT_Magic_Url_Base` (theme `dt-reports/`). Auth is a `public_key` bearer token in the URL (`?parts[public_key]=...`). For each magic-link app: token generation (CSPRNG? length?), validation (`verify_rest_endpoint_permissions_on_post` — is the key resolved and checked before the handler acts? the verifier compares `post_id` as `(int)`, so check what the handler does with the raw value), expiry (often none), rate limiting (usually none), scope (which post/user/fields the token grants; does any handler — reads included — accept a client-chosen post type, id, field list or count beyond what the app's UI needs?), injection (free text into emails or stored and rendered), logging (never log `public_key`). Note: the theme also mirrors user-app keys into the user's contact postmeta, and `DT_Posts::get_post` returns unregistered postmeta keys verbatim — any secret a plugin stores in postmeta is readable by whoever can view that record.

### E. Site-link tokens
`md5(site_key . hour)` with a 256-bit secret, same algorithm on both linked sites. Changing the algorithm breaks interop. Comparison should use `hash_equals`.

### F. Plugin-specific angles
{{PLUGIN_ANGLES}}

## False-positive traps (down-rate or refute)
- `__return_true` alone → not a bug; trace to the gate.
- "Anonymous" claims on non-`/dt-public/` REST routes → blocked by the wall; floor is "any authenticated user".
- Mapbox `pk.` / Google frontend keys shown to logged-in users → public-by-design.
- Cross-record duplicate-detection existence oracles → often by design.
- Admin-only endpoints (`manage_dt`, `manage_options`) → an admin can already do worse; low unless it crosses an app-admin vs infra-admin boundary (network secrets, SSRF to internal services or cloud metadata, arbitrary file write).
- Registration-related issues → off by default.
- Bugs in files the plugin never loads → dead code, info only.

## Method
1. Attack-surface map: every `register_rest_route` (namespace, methods, permission_callback, the inner gate), `wp_ajax_*` / `wp_ajax_nopriv_*`, `admin_post_*`, shortcodes, magic-link apps, upload handlers, option writes (and their nonces/caps), `wp_localize_script` and inline JSON payloads, tiles, custom fields, cron jobs, outbound HTTP calls. Mark each anonymous / authenticated / admin.
2. Class sweep, source → sink: SQLi (`$wpdb` without `prepare`, or `prepare` with concatenated identifiers), XSS (unescaped PHP output, jQuery `.html()` / `innerHTML` / template literals of server, user or model data — including attribute values), CSRF / missing nonce on state-changing admin forms and ajax, missing authz, SSRF (`wp_remote_*` vs `wp_safe_remote_*`, raw cURL protocols, redirects), object injection (`unserialize` / `maybe_unserialize` on request input), file upload, secrets/PII in logs (`error_log`, `dt_write_log`, `console.log` of responses), plus the plugin-specific angles in F. Dependency audit.
3. Authorization deep-dive: how contact data reaches responses and outbound requests; any `check_permissions=false` reachable from a request; direct table queries; magic-link scope; private fields (`private: true` values are per-user) flowing into shared storage.
4. Refute each candidate yourself before keeping it.

## Output
Write your report to the path given in your task. Format:

```
# <reviewer> — {{PLUGIN}} security review

## Attack surface
(table: entry point | file:line | auth level | touches contact data? | notes)
(list which files are loaded and which are dead code)

## Findings
### F<n>. <title>
- Severity: critical | high | medium | low | info
- Reachability: anonymous | multiplier | elevated role | admin-only
- Location: path/to/file.php:LINE (and related lines)
- Source → sink: the concrete data flow
- Exploit scenario: concrete request/inputs and what the attacker gets
- Why it survives refutation: which architecture fact you checked and why it doesn't save it
- Suggested fix: one or two sentences
- Live check that would confirm it: (optional)

## Refuted / down-rated candidates
(one line each: what it looked like, why it isn't a bug)

## Dependency audit
(library | version | known issues | reachable?)
```
Paths in the report are relative to the plugin root; prefix theme paths with `theme:`. Your final message back should be a short summary (finding titles + severities) and the report path.
