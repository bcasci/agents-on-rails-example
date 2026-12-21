# Example: agents-on-rails-blueprint applied to Rails

> [!IMPORTANT]
> **Welcome! This repository is an example.** It shows what a Rails repo can look like once
> [agents-on-rails-blueprint](https://github.com/bcasci/agents-on-rails-blueprint) has been applied to it.
> Yours will look different, and that is the idea: you add the last pieces yourself and choose the
> standards and tools that suit your team. When you are ready to start, follow the blueprint.

This example was built from blueprint **v0.1.0**, the First stage only, on Rails 8.1.

It has no product features. It is `rails new` plus the First stage of the blueprint, applied by
an AI coding agent (Claude Code) that followed the blueprint's `AGENTS.md`. The commits show each
step in order. It changes when the blueprint does, or for fixes and upgrades, not to add features.

This repository's version matches the blueprint's: tag `v0.1.0` here was built from tag `v0.1.0` there.

## The choices made here

The blueprint leaves these choices to you. This example made them:

| Choice | Used here |
| --- | --- |
| Style checker | StandardRB, with standard-rails |
| Tests | Minitest with fixtures |
| Security scan of the code | Brakeman |
| Security scan of the gems | bundler-audit |
| AI coding agent | Claude Code |
| CI (the checks that run on every pull request) | GitHub Actions |

## What is in it

- `config/harness.yml`: the settings of the checks that steer the agent, in one file only the owner changes. Its `checks` section is the one list of every check, and when each runs (commit, push, CI).
- `bin/checks`: runs the steps of that list for one moment: `bin/checks commit`, `bin/checks push`, `bin/checks ci`.
- `.githooks/pre-commit` and `.githooks/pre-push`: git hooks that call `bin/checks`. `bin/setup` turns them on.
- `config/ci.rb`: Rails' own `bin/ci` reads the `ci` steps of that list. `.github/workflows/ci.yml` runs `bin/ci` on every pull request and every push to `main`.
- `.claude/settings.json` and `.claude/hooks/pre-bash-guard.rb`: an agent hook that refuses shell commands that skip the git hooks (such as `git commit --no-verify`) or read the Rails credentials.
- `CLAUDE.md` and `AGENTS.md`: the instructions the agent reads first. `docs/standards/`: the first two standards.
- `VERSION` and `CHANGELOG.md`: the current version and what each version holds. When `VERSION` changes on `main`, `.github/workflows/release.yml` creates the tag and the GitHub release.

## Try a refused commit in a minute

You need Ruby 3.3.14 and Bundler.

```bash
git clone https://github.com/bcasci/agents-on-rails-example.git
cd agents-on-rails-example
bin/setup --skip-server          # installs gems, turns on the git hooks, prepares the database
printf 'x = {:a=>1}\n' > app/models/bad_style.rb
git add app/models/bad_style.rb
git commit -m "Try a badly styled file"
```

The commit hook runs the `standardrb` step on the staged file, finds the style problems, and refuses
the commit. Its findings are in `tmp/checks/standardrb.json`. Run `bin/standardrb --fix`, stage the
file again, and the commit goes through. Remove the file when you are done.

## Two security findings from rails new, fixed

A fresh `rails new` app (Rails 8.1 on Ruby 3.3.6) failed `bin/ci` with two Critical findings. Both were
fixed by upgrading, not by adding them to an ignore list:

- Brakeman reported that Ruby 3.3.6 has a remote code execution problem (CVE-2026-132825). This repo now
  uses Ruby 3.3.14, the release that fixes it, in `.ruby-version` and the `Dockerfile`.
- bundler-audit reported two Critical advisories in the `image_processing` gem 1.14.0. This repo now uses
  2.3.1. Version 2 no longer installs an image library, so the `Gemfile` adds `ruby-vips`, which Active
  Storage uses by default.

`bin/ci` passes. Each step's findings are in `tmp/checks/`.

## License

MIT, the same as the blueprint.
