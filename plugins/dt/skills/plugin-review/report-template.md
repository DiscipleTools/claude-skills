# {{PLUGIN}} — combined security review ({{DATE}})

- **Target:** plugin `{{PLUGIN}}` v{{VERSION}}, branch `{{BRANCH}}`, HEAD `{{COMMIT}}`. Theme v{{THEME_VERSION}} (`{{THEME_COMMIT}}`). WordPress {{WP_VERSION}}.
- **Reviewers:** three independent static reviews from the same brief (`brief.md`): {{REVIEWER_MODELS}}. Raw reports are in this folder.
- **Method:** {{static only | static, then live verification on <site> (subsite <slug>, fake secrets, local request catchers)}}. Claims that only some reviewers made, or that one reviewer refuted, were checked by the lead reviewer against the theme and WordPress core.
- **Status:** {{what is fixed, in which commit, pushed or not; what is logged elsewhere; what is open}}.
- **Theme paths** are prefixed `theme:`. Other paths are relative to the plugin root.

## Bottom line

{{One or two sentences: is there an anonymous or multiplier bypass? Then the top 2–4 risks as a numbered list, each ending with its status in bold once known.}}

## Remediation ledger

Severity = reachability × blast radius. Where the reviewers rated a finding differently, all ratings are shown ({{initials legend}}).

| # | Finding | Severity | Reachability | Found by | Verified | Repo | Status |
|---|---|---|---|---|---|---|---|
| L1 | | | | | | plugin | Open |

## Fix log (commit `{{FIX_COMMIT}}`)

{{Add once fixes land. One row per fixed finding.}}

| # | What changed | Live re-test |
|---|---|---|
| | | **Before:** … **After:** … |

{{Behavior changes a site admin would notice; pre-existing lint errors left alone.}}

---

## L1. {{title}} — {{severity}}

{{Found by / disagreement note, if any.}}

- **Where:**
- **How:**
- **Why it counts:** {{which architecture fact fails to save it}}
- **Fix:**
- **Live check:**

---

## Ruled out by the reviewers

- **{{candidate}}:** {{why it isn't a bug}}

## Live checks

{{What was confirmed or re-tested live, then what is still to do.}}

Test data on {{site/subsite}}, to remove once retesting is done:
- {{users, options, records, mu-plugins}}
