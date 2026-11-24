Below is a distilled template (copy‑paste ready) followed by a style guide that captures the recurring patterns in recent Disciple.Tools Theme releases. I based this on the last three feature releases (1.69.0, 1.70.0 and 1.71.0). ([GitHub][1], [GitHub][2], [GitHub][3])

[1]: https://github.com/DiscipleTools/disciple-tools-theme/releases/tag/1.69.0
[2]: https://github.com/DiscipleTools/disciple-tools-theme/releases/tag/1.70.0
[3]: https://github.com/DiscipleTools/disciple-tools-theme/releases/tag/1.71.0

---

## Template

```markdown
## What's New in {VERSION}

* Headline feature 1 – one‑line benefit statement
* Headline feature 2 – one‑line benefit statement
* …(keep to 4‑6 bullets)

---

## New Features

### {Feature A}
* Key capability 1 – short explanation
* Capability 2 …

### {Feature B}
Paragraph description (1–3 short sentences).

---

## Improvements
* Improvement bullet 1
* Improvement 2 …

## Fixes
* Bug #123 – concise description
* …

## Translation Updates
* Language list or "Community translations from Weblate"

---

## Contributors
* @username – fun, 3‑5‑word accolade
* …


## Community
Love these improvements? [Support development with a financial gift](https://give.disciple.tools).  
Share your ideas and connect with others in the Disciple.Tools community: [https://community.disciple.tools](https://community.disciple.tools)

Full Changelog: [`{prev}...{VERSION}`](https://github.com/DiscipleTools/disciple-tools-theme/compare/{prev}...{VERSION})
```

---

## Style Guide

### Document Order
Follow the template blocks in this exact sequence:

1. What's New
2. New Features
3. Improvements
4. Fixes
5. Dev Upgrades
5. Translation Updates
6. Contributors
7. Community
8. Full Changelog

If a section has nothing to say, leave it out entirely.
Keep the Community section exactly like the template.

### Headings
* Use `##` for the top‑level sections above
* Use `###` for subsections that explain individual features
* Never nest deeper than `###`

### Bullets
* Start bullets with `*`
* Keep each line under ~120 characters
* Begin with a Title‑Case phrase, add a space, an en‑dash (–), then a concise description
* Omit the period at the end if it's a single sentence

### Tone
Friendly, concise, and benefit‑oriented. Prefer active voice. A little playful language is welcome, but technical clarity comes first.

### Images & GIFs
Add screenshots or short GIFs directly beneath the relevant `###` subsection when a visual change matters. Keep them roughly 800 px wide or less.

### Contributor Shout‑outs
Create a `## Contributors` section. List each GitHub handle with a light‑hearted 3‑to‑5‑word accolade:

```markdown
* @username – duplicate‑finder wizard
```

### Links
Use inline Markdown links. For the changelog link, point to GitHub's compare view:

```markdown
Full Changelog: [v1.70.0…v1.71.0](https://github.com/…/compare/v1.70.0...v1.71.0)
```

### Version Types
* **Feature releases (x.y.0)**: follow the full template above
* **Patch / hotfix releases (x.y.z)**: you may shorten to What's Changed → Fixes → Full Changelog → Contributors

### Excerpt
When GitHub asks for a "Release summary" (or you need a blog‑post preview), reuse the bullet list under What's New.

### Grammar & Punctuation
Capitalize headings. After the dash in each bullet, use sentence case. Do not add trailing periods to single‑sentence bullets.

### Quick Checklist before Publishing

1. Version number & compare link updated
2. All headings present / removed as needed
3. Bullets follow Title – Description pattern
4. No trailing periods on single‑sentence bullets
5. Links tested, images sized
6. Contributor list accurate and fun

Use this template + checklist to keep every future Disciple.Tools release readable, consistent, and user‑focused.


## Excerpt
Generate a show exceprt of a couple sentences. It should describe the most important or fun things of the release.