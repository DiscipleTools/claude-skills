---
name: security-review
description: Run a layered, multi-agent security review of a Disciple.Tools plugin or theme, centered on protecting contact PII. Use when asked to security-review, audit, or pentest a D.T plugin/theme. Encodes D.T's security architecture (the REST auth wall, the __return_true + model-layer auth pattern, can_view/can_access gates, magic links, site-link tokens) so a fresh chat can run the review effectively without re-deriving it.
---

# Disciple.Tools Security Review Playbook

A repeatable process for security-reviewing a Disciple.Tools **plugin** (or the theme). The goal is singular: **protect contact PII and the people it represents.** D.T stewards sensitive contact data and precise geolocation for organizations often working with vulnerable people in restrictive regions — a contact-data or location leak can be life-threatening. Optimize for *correct* findings (real, reachable, verified), not a long list.

Run this from the plugin's directory. The plugin runs **alongside the D.T theme**, which provides the security primitives below — have the theme available too (`wp-content/themes/disciple-tools-theme` in the same WordPress install; if it isn't there, ask the user where their checkout is) since the plugin depends on it.

---

## 0. The one thing that makes this review work: D.T's security architecture

Read this first. Most false positives come from not knowing these facts; most real bugs are violations of them.

### A. The global REST auth wall (the theme provides it)
`disciple-tools-theme/dt-core/configuration/restrict-rest-api.php` registers `rest_authentication_errors => dt_dra_only_allow_logged_in_rest_access` **unconditionally** (for WP ≥ 4.7). It rejects **every unauthenticated REST request with 401** EXCEPT:
- paths containing **`/dt-public/`**
- exactly `wp-json/jwt-auth/v1/token` and `/token/validate`
- paths listed in the `dt_api_whitelist` option (admin-configured, empty by default)
- anything approved by the **`dt_allow_rest_access`** filter (the login `dt/v1/session/*` routes and **magic-link app roots** add themselves here)
- requests bearing a valid **site-link transfer token** in the `Authorization` header

**Consequence for a plugin:** its *anonymous* attack surface is ONLY — (1) routes it registers under a `/dt-public/` namespace, (2) its **magic-link app** routes (whitelisted via `authorize_url`), and (3) anything it adds to `dt_allow_rest_access` / `dt_api_whitelist`. **Everything else requires authentication.** Verify this live: an unauthenticated `curl` of a non-public route returns `{"code":"rest_cannot_access",...,"status":401}`. If it returns data, it's genuinely anonymous — scrutinize hard.

### B. The `__return_true` + model-layer auth pattern (NOT a bug by itself)
D.T routes overwhelmingly register `permission_callback => '__return_true'` and enforce authorization **inside the handler / model layer**. The crown-jewel gates live in `disciple-tools-theme/dt-posts/posts.php`:
- `can_access($post_type)` — type-level (`access_<type>` or `dt_all_access_<type>`)
- `can_view($post_type,$post_id)` — per-record VIEW (`view_any_<type>` cap OR a `dt_share` row)
- `can_update($post_type,$post_id)` — per-record UPDATE (`update_any_<type>` OR a `dt_share` row)
- `can_create`, `can_delete`
`DT_Posts::get_post/list_posts/update_post` call these. So **`__return_true` is not a finding** (a typical install has ~100 of them by design). A route IS vulnerable only when:
1. its handler never calls a model gate (reads/writes contact data with only a logged-in check), OR
2. it calls `DT_Posts::get_post(...,$check_permissions=false)` / `update_post(...,false)` on attacker-reachable input, OR
3. it queries `wp_posts`/`postmeta`/`dt_activity_log`/`dt_share` **directly**, bypassing the viewable-records filter, OR
4. the gate itself is flawed (wrong cap, type-juggling, anonymous edge case).

### C. The roles you actually attack as
- **`multiplier`** = the default low-privilege field-worker role (`access_contacts` + `create_contacts`, but NOT `view_any_*`, `dt_all_access_*`, `list_users`, `manage_dt`). It can create contacts and see ONLY records assigned/shared to it. **This is the realistic low-privilege attacker** — self-registerable where registration is on. Most real findings are "a multiplier can do/see more than it should."
- **`dispatcher`/`strategist`/`dt_admin`** — hold `view_project_metrics` / `dt_all_access_contacts` etc. Some endpoints (e.g. metrics) only register for these.
- **anonymous** — blocked by the auth wall except the surfaces in (A).
- Registration is **OFF by default** (gated by WP `users_can_register` + the multisite `registration` option + D.T's `dt_enable_registration`).

### D. Magic links — THE crown-jewel surface for plugins
Many D.T plugins ARE magic-link apps (public forms: surveys, registration, self-updates). Base classes: `DT_Magic_URL` / `DT_Magic_Url_Base` (theme `dt-reports/`). A magic link authenticates by a **`public_key` bearer token in the URL** (`?parts[public_key]=...`). For every magic-link app the plugin registers, check:
- **Token generation** — entropy/randomness source, length, predictability (must be CSPRNG, long).
- **Validation** — `verify_rest_endpoint_permissions_on_post`; does it actually resolve+check the key before the handler acts?
- **Expiry** — magic links often have **no theme-side expiry**; depends on the bulk-magic-link-sender plugin. Note if a token never expires.
- **Rate limiting** — usually none.
- **Scope** — what the token grants: which post/user, which fields. Does the handler read/write **beyond** that scope (other records, privileged fields like `assigned_to`/roles/status)?
- **Injection** — free-text fields reflected into outbound emails (HTML/header injection) or stored and rendered (XSS).
- **Logging** — never log the `public_key` (it's a live credential).

### E. Site-link tokens (cross-site; don't break interop)
`md5(site_key . hour)` with a 256-bit `site_key` secret; the same algorithm runs on both linked sites. Changing the algorithm (e.g. → HMAC) **breaks linked sites** unless versioned. `hash_equals` for comparison is safe (token unchanged).

### F. Dependencies
Plugins bundle their own libraries (not composer runtime). Fingerprint versions, match known CVEs, and check whether the plugin's *usage* exposes the vuln (reachability).

---

## 1. Methodology — five layered phases + remediation

Each phase feeds the next. If **ultracode is on**, run each phase as a `Workflow` (fan-out subagents, adversarially verify, synthesize). If not, run agents/inline. Always **adversarially verify** before reporting anything as real.

Write outputs to a `security-review/` folder in the plugin (or alongside it): `phase1-…`, `phase2-…`, `phase3-…`, `phase4-…`, `phase5-…`, and a consolidated **`FINAL-REPORT.md`** with a remediation ledger.

### Phase 1 — Attack-surface map + threat model
Inventory every entry point: `register_rest_route` (note namespace, methods, `permission_callback`, and the inner gate the handler calls), `wp_ajax_*`/`wp_ajax_nopriv_*`, `add_shortcode`, `admin_post_*`, magic-link apps, `$_FILES`/upload handlers, option writes, custom post types/tiles/fields, webhooks/integrations. For each: auth mechanism, inputs, whether it touches contact data, anonymous-or-not (apply the auth wall from §0A). Produce a ranked **hotspot list** + the worst-case attack paths, centered on contact-data exposure.

### Phase 2 — Vulnerability-class sweep + dependency audit
Confirm/refute each hotspot by **reading the real code source→sink**. Plus broad class sweeps: SQLi (`$wpdb` without `prepare`, or `prepare` with concatenated identifiers/values), XSS (unescaped output, `.html()`/`innerHTML` of server/user data, unescaped `wp_localize_script`), CSRF/missing-authz, file-upload (no magic-byte/MIME/size validation), SSRF (`file_get_contents`/`wp_remote_*` on request-derived URLs), PHP object injection (`unserialize`/`maybe_unserialize` on request input), secrets/PII in logs (`error_log`/`dt_write_log` of params/passwords/tokens/keys). Plus the dependency/CVE audit (§0F). Carry the §0 false-positive traps.

### Phase 3 — Authorization deep-dive
If the plugin defines its own post types or queries contact data, audit how it enforces visibility: does it route through `DT_Posts`/`can_view`, or query directly? Field-level visibility, sharing/assignment escalation, any `check_permissions=false` reachable from a request, magic-link scope enforcement (§0D). This is where logic flaws hide that pattern-scanners miss.

### Phase 4 — Adversarial verification (refute by default)
For EVERY candidate finding, an independent skeptic re-reads the code and tries to **refute** it, applying §0 consistently (especially: is it actually anonymous, or behind the auth wall? is there a compensating model-layer gate? is the route even registered/reachable?). Default to refuted/downgraded if you can't build a concrete, reachable exploit. Separately audit the genuinely-anonymous surface (the plugin's `/dt-public/` + magic-link routes) — that's where a real anonymous finding could exist. Lock final severity = (reachability) × (contact-data/integrity/privilege blast radius).

### Phase 5 — Dynamic verification against a running site
Prove the survivors. See §2.

### Remediation — one finding at a time
After the review, walk findings **highest-impact first, one at a time**: explain the issue + proposed fix + risk → let the user decide fix/skip/accept-by-design → apply → verify (`php -l` + `vendor/bin/phpcs`, re-test live where possible) → commit → next. Be honest: down-rate findings when the threat model is weak (admin-only, off-by-default, frontend keys, by-design behavior). Surface design/policy decisions to the user rather than guessing.

---

## 2. Dynamic verification — how to actually prove it

Ask the user for the local site URL and **a low-privilege Multiplier account** (username + password). Use admin too if available, but the Multiplier is what proves the real findings.

**Mint a token** (the JWT endpoint is open by design):
```bash
JWT=$(curl -sk -X POST 'https://SITE/wp-json/jwt-auth/v1/token' \
  -H 'Content-Type: application/json' -d '{"username":"USER","password":"PASS"}' \
  | python3 -c "import sys,json;print(json.load(sys.stdin)['token'])")
# then: -H "Authorization: Bearer $JWT"
```

**The differential test (the money shot for IDOR/leaks):** compare what the Multiplier is *allowed* to see vs what an endpoint *returns*. E.g. `GET /wp-json/dt-posts/v2/contacts` (their authorized set) vs the suspect endpoint with `{"post_type":"contacts"}` — if the endpoint returns more, it bypasses the share gate. Confirm a leaked record is non-viewable with `GET /wp-json/dt-posts/v2/contacts/<id>` → expect `403`.

**Auth-wall probe:** unauthenticated `curl` of the endpoint → `401 rest_cannot_access` confirms it's NOT anonymous; data back means it IS (a `/dt-public/`/magic-link/whitelisted route).

**Gotchas that bit this reviewer:**
- **JWT-vs-cookie load-order**: routes registered *inside* the `disciple_tools_loaded` hook (fires on `init` pri 100) behind a capability check will **404 for a JWT request** — because JWT resolves the user later (via `determine_current_user`, after `init`), so the cap check sees user 0 at registration time and skips the route. **This 404 is a test artifact, not an access gate.** Re-check via a cookie+nonce session or by reading the registration condition. (This is common for metrics/records endpoints.)
- **`wp_http_validate_url` misses link-local** `169.254.0.0/16` (cloud metadata) — verify SSRF fixes against `http://169.254.169.254/`, not just `127.0.0.1`. Add a `filter_var($ip, FILTER_VALIDATE_IP, FILTER_FLAG_NO_PRIV_RANGE|FILTER_FLAG_NO_RES_RANGE)` check.
- Get the comm-channel right when testing oracles (an email value queried as `contact_phone` returns empty — looks safe, isn't).

**Be non-destructive & clean up:** prove SQLi with an error-based probe (a single quote → SQL error vs 200), **never** fire a real object-injection/deserialization payload at a live site; for write/authz tests, add then remove the test share/user and verify the original state is restored. Tokens are ephemeral; don't leave created users behind. If you must trigger a lockout/throttle test, cache a working token first (it survives for the endpoints you still need).

---

## 3. Remediation conventions (so CI passes)

- **Verify each fix:** `php -l <file>` and `vendor/bin/phpcs <file>` (exit 0). The pre-commit hook runs `phpcbf` + eslint/prettier, but **CI's `phpcs` is stricter than `phpcbf`** — e.g. it rejects an inline assignment in an `if` condition ("Assignments must be the first block of code on a line"). Pull assignments onto their own line.
- **WordPress coding standards:** 4-space indent (not tabs). **All user-facing strings must be translatable** — `sprintf( __( '%s …', 'PLUGIN_TEXT_DOMAIN' ), $var )` with a `/* translators: */` comment, not raw concatenation.
- **Commits:** lowercase imperative, subject < 72 chars; bullet points for multi-part. **No `Co-Authored-By` lines.** One finding per commit.
- **Comments document the code as it is now**, not the change/old behavior.
- **PR:** base on the repo's **default branch** (check `gh repo view --json defaultBranchRef`; D.T repos vary between `master`, `main` and `develop`). Confirm the target remote first (don't push to upstream `DiscipleTools/*` unless intended). For a public PR, keep the title/body measured — describe the hardening by area, not step-by-step exploits — but note up front whether anything is unauthenticated-exploitable.
- **Reporting:** vulnerabilities in D.T code are reported privately by email per the theme's `SECURITY.md`, never as public GitHub issues.

---

## 4. False-positive traps (down-rate or refute these)

- `__return_true` alone → not a bug (model-layer auth). Trace to the gate.
- "Anonymous" claims on non-`/dt-public/` routes → blocked by the auth wall; downgrade to "any authenticated user" (the Multiplier floor).
- Mapbox `pk.` / Google frontend keys exposed to logged-in users → public-by-design frontend keys, already shipped to the browser; defense-in-depth, not a leak. (Ensure referrer restrictions; rotate only if abused.)
- Cross-CRM duplicate-detection existence oracles → often by-design (dedup needs org-wide existence).
- Site-link `md5(secret.hour)` → gated by a 256-bit secret (unforgeable); fix the comparison (`hash_equals`), don't change the algorithm (interop).
- Open-registration default role → registration is off by default; an admin enabling it wants working Multipliers.
- Admin-only endpoints (`manage_dt`+`install_plugins` etc.) → an admin can already do worse; SSRF/file-write here is low unless it crosses an app-admin-vs-infra-admin boundary.

---

## 5. Kickoff prompt (paste into the new chat, from the plugin dir)

> Do a security review of this Disciple.Tools plugin: `<path>`. The goal is to protect contact PII and the people it represents. Use the `/dt:security-review` skill/playbook. The D.T theme is at `<theme path>` and the plugin depends on it. Run the layered process (attack-surface map → class sweep + deps → authz deep-dive → adversarial verification → dynamic verification), apply the false-positive traps, and write phase reports + a FINAL-REPORT.md with a remediation ledger to `security-review/`. A local site is at `<url>`; I can provide a low-privilege Multiplier account for live verification. After the review, walk me through findings one at a time (highest impact first) so I can decide fix/skip/accept before each commit.

Adapt the depth to the ask ("find any bugs" → lean; "thorough audit" → larger fan-out + multi-vote adversarial verification). When unsure, verify against the running site — it both proves the worst finding and catches gaps in your own fixes.
