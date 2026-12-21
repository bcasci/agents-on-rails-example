# Changelog

Each version of this example is a git tag and a GitHub release. It has the same number as the version of
[agents-on-rails-blueprint](https://github.com/bcasci/agents-on-rails-blueprint) it was built from.
A pull request adds its entry under Unreleased.

## [Unreleased]

- The README and `AGENTS.md` now open by saying that this repo is an example.

## [0.1.0] - 2026-12-21

A new Rails 8.1 app with the First stage of [agents-on-rails-blueprint](https://github.com/bcasci/agents-on-rails-blueprint) v0.1.0 applied by Claude Code. It shows one possible result. It is not a template.

- Choices: StandardRB, Minitest, Brakeman, bundler-audit, Claude Code and GitHub Actions.
- One settings file, `config/harness.yml`, that only the owner changes. Its `checks` section is the one list of checks, run by git hooks at commit and push, and by `bin/ci` locally and in GitHub Actions.
- An agent hook refuses commands that skip the git hooks or read the Rails credentials.
- Every check passes. Two Critical findings from `rails new` were fixed by upgrading Ruby to 3.3.14 and image_processing to 2.3.1.

The README shows how to try a refused commit in a minute.
