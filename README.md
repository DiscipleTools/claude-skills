# Disciple.Tools Claude Code skills

[Claude Code](https://code.claude.com) skills for working on the [Disciple.Tools](https://disciple.tools) theme and plugins: cutting releases, retiring plugins, and security reviews.

This repo is a Claude Code plugin marketplace (`disciple-tools`) with one plugin (`dt`). Once you install it and turn on auto-update, you get new and improved skills whenever this repo changes.

## Skills

| Command | What it does |
|---|---|
| `/dt:theme-release` | Release the theme: bump the version, commit, tag, push, merge back to `develop`, update the version-control JSON, and publish release notes. |
| `/dt:plugin-release` | Release a plugin: bump the version, commit, tag, push, and publish release notes. |
| `/dt:plugin-retire <plugin>` | Retire a plugin whose features moved into the theme: ship a final release that loads nothing, mark the README deprecated, and archive the repo. |
| `/dt:plugin-template-sync [plugin]` | Compare a plugin with the current plugin starter template, list the template updates it's missing with a recommendation for each, then apply the ones you pick on a branch, one commit each. |
| `/dt:plugin-review <plugin>` | Security-review a plugin with several independent reviewers, merge the findings, verify them on a local dev site, then fix them one commit at a time. |
| `/dt:security-review` | The D.T security playbook (auth wall, model-layer permissions, magic links, site links, false-positive traps). `plugin-review` builds on it, and it also works on its own. |

Claude also picks these skills up on its own when you ask for something they cover, e.g. "release this plugin".

## Install

### Claude Code (terminal, VS Code, JetBrains, desktop)

In a Claude Code session:

```
/plugin marketplace add DiscipleTools/claude-skills
/plugin install dt@disciple-tools
```

Or from a shell:

```bash
claude plugin marketplace add DiscipleTools/claude-skills
claude plugin install dt@disciple-tools
```

### Turn on auto-update

Auto-update is **off by default** for marketplaces that aren't Anthropic's. Turn it on once:

1. Run `/plugin` and open the **Marketplaces** tab.
2. Select `disciple-tools` and turn on auto-update.

Or add this to `~/.claude/settings.json`:

```json
{
  "extraKnownMarketplaces": {
    "disciple-tools": {
      "source": { "source": "github", "repo": "DiscipleTools/claude-skills" },
      "autoUpdate": true
    }
  }
}
```

Claude Code checks for updates in the background a few minutes after you start a session. Updates apply the next time you start Claude Code, or straight away with `/reload-plugins`. To update by hand: `claude plugin marketplace update disciple-tools`.

### Claude Code on the web

Cloud sessions at [claude.ai/code](https://claude.ai/code) don't use plugins installed on your computer. Add the marketplace to your claude.ai account at [claude.ai/customize/plugins](https://claude.ai/customize/plugins) (`DiscipleTools/claude-skills`), then install `dt`. Marketplaces added there are kept up to date for you.

## Requirements

- [GitHub CLI](https://cli.github.com) (`gh`), logged in.
- **Releases** need push access to the repo being released. The theme release also needs push access to `DiscipleTools/disciple-tools-version-control`.
- **Retiring a plugin** needs admin access to its repo, so it can be archived.
- **Security reviews** need a local D.T dev site with WP-CLI for live testing. The skill uses `wp` if it's on your PATH, detects [Local](https://localwp.com) sites on macOS and Linux, and otherwise asks how you run WP-CLI (DDEV, Lando, wp-env, …).
- **Optional:** [Codex CLI](https://github.com/openai/codex), which `plugin-review` can use as an extra reviewer. It asks first, because Codex sends the code it reads to OpenAI.

The skills find the theme and plugin checkouts from where you run Claude Code. Start Claude Code in your WordPress install or inside the theme or plugin repo. If a skill can't find something, it asks.

Release notes drafts are saved to `wp-content/releases/` in the WordPress install around the checkout, outside the theme and plugin repos.

## Security issues

Don't post vulnerabilities as GitHub issues or PRs. Report them by email to the D.T team as described in the theme's [SECURITY.md](https://github.com/DiscipleTools/disciple-tools-theme/blob/master/SECURITY.md).

## Contributing

Each skill is a folder under `plugins/dt/skills/` with a `SKILL.md` and any supporting files. Keep skills generic: no machine-specific paths, site names, credentials or personal tooling. Find things relative to the current checkout, or ask.

To try your changes locally, add your clone as a marketplace in place of the GitHub one. Skills then load straight from your working copy at every session start:

```
/plugin marketplace remove disciple-tools
/plugin marketplace add /path/to/claude-skills
/plugin install dt@disciple-tools
```

Or test without installing: `claude --plugin-dir /path/to/claude-skills/plugins/dt`.

Check the manifests before pushing:

```bash
claude plugin validate .
```

`plugin.json` has no `version` field, so every commit to the default branch reaches users with auto-update on. Merge to the default branch only when a change is ready to ship.
