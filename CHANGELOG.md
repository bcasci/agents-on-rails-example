# Changelog

Each version of this example is a git tag and a GitHub release. It has the same number as the version of
[agents-on-rails-blueprint](https://github.com/bcasci/agents-on-rails-blueprint) it was built from.
A pull request adds its entry under Unreleased.

## [Unreleased]

- The README says who made the blueprint, and links to Boswell, the product it comes from, and to how that product is run.
- Upgraded nokogiri to 1.19.8, rdoc to 8.2.0 and bootsnap to 1.27.1. Each fixes a security advisory that made the `bundler-audit` step fail.

## [0.2.0] - 2026-12-21

- A skill, `add-a-model`, in `.claude/skills/`: the steps for a new model, from the generator to a proven test, and how to tell it worked.
- `app/models/AGENTS.md`, a short checklist for a change to a model that points to the models standard. `CLAUDE.md` beside it is a link to it, so Claude Code loads it when it works on a file in that folder.
- Approved exceptions: `config/harness.yml` has an `exceptions` section with one real entry, which lets one test file break the rule against `skip`. The new step `exceptions` runs `bin/check-exceptions` in CI. It fails when a comment turns off one of our linter rules with no entry.
- `bin/rails test` skips the tests of the Herb rules on a machine without Node, instead of failing. CI has Node and runs them.
- `config/harness.yml` now also holds the limits and a list of files that only the owner may merge a change to. The entries of that list are commented out in this example, so agents can keep it current. `AGENTS.md` tells the agent to merge only through `bin/merge`.
- `config/harness.yml` has a `generators` section, so a new model or test file must come from its generator. A new `generator-todos` step runs at commit and in CI, and fails while a decision that a generator marked is still open.
- `bin/merge`, the script an agent merges through. It refuses while a status has not passed, and it leaves a change to a rule file to the owner.
- `bin/check-limits`, a check for a number that may only improve, here lines of test per line of code, with a limit of 1.65.
- A second status on every pull request, `review`. It passes when every line of the acceptance checklist is ticked, and its text says that no agent reviewed the code. The step that runs a reviewing agent is in the workflow, commented out, because it needs a credential.
- A weekly job, `bin/weekly-cleanup`, that looks for tests slower than 10 seconds, and keeps them in one GitHub issue.
- A pull request template that holds the acceptance checklist, a script that says whether every line of it is ticked, and `REVIEW.md`, which says which problems block a merge.
- An agent hook refuses a file edit on a branch until the acceptance checklist of the change has a line, and names the file to write it in.
- An agent hook runs when the agent tries to finish. Its `done?` method is a stub that lets the agent stop, with real checks beside it as commented code.
- Two generators: `custom:model` and `custom:test_file`. The files they make cite the rules in `docs/standards/` and mark each decision the agent must still make. A citation of a rule that does not exist stops the generator before it writes a file. `bin/check-generator-todos` fails while a mark remains.
- An agent hook that refuses a new file written by hand when `config/harness.yml` lists its kind under `generators`.
- The hook that refuses unsafe commands has a marked place for a repo's own refusals.
- `models.md` has rules for associations, scopes and callbacks, and its rules have IDs that code can cite. Two rules in `testing.md` have one too.
- One small feature, so that the examples have code to act on: a page that lists customers, each with the date of its last order, or "No orders yet". It has two models, `Customer` and `Order`, one controller, one page, and tests.
- A check for repeated queries, on for every test: a test fails when one query runs once per row of a list, and the failure names the query and a likely fix. It uses the Prosopite gem, and ignores the queries that load fixtures.
- Three custom Ruby linter rules, run by StandardRB: no `save(validate: false)`, no data change in a migration, and no `sleep` or `skip` in a test. Each has a test, and a message that names the fix and the standard behind it.
- A linter rule, `Custom/NoDefaultScope`, that refuses `default_scope` in a model. It reuses RuboCop's `Rails/DefaultScope`, which standard-rails switches off.
- Two custom ERB linter rules, for Herb: no text typed into a view, and no `if`, `unless` or `case` in an output tag. They are tested the same way. A new `herb` step in `config/harness.yml` runs Herb at commit, at push and in CI.
- Three new standards explain the rules: `models.md`, `migrations.md` and `views.md`. `testing.md` has three new rules.
- The README and `AGENTS.md` now open by saying that this repo is an example.
- A commit and a push check the style of a changed agent hook too. Before, only CI did, because the pattern `*.rb` does not match the hidden folder `.claude/`.
- The hook that refuses unsafe commands also refuses `config/*.key`, `kamal secrets` and `.kamal/secrets`, copied from the blueprint.
- The hook that refuses unsafe commands also reads a git command after a word of the shell (`if ...; then`, a loop, `{`, `!`) and after `timeout`. Before, `if true; then git commit -n; fi` got through. The change is copied from the blueprint.
- `docs/standards/harness.md`, a short standard that says which parts of the harness to test and how, what not to test, and when to add a check.

## [0.1.0] - 2026-12-21

A new Rails 8.1 app with the First stage of [agents-on-rails-blueprint](https://github.com/bcasci/agents-on-rails-blueprint) v0.1.0 applied by Claude Code. It shows one possible result. It is not a template.

- Choices: StandardRB, Minitest, Brakeman, bundler-audit, Claude Code and GitHub Actions.
- One settings file, `config/harness.yml`, that only the owner changes. Its `checks` section is the one list of checks, run by git hooks at commit and push, and by `bin/ci` locally and in GitHub Actions.
- An agent hook refuses commands that skip the git hooks or read the Rails credentials.
- Every check passes. Two Critical findings from `rails new` were fixed by upgrading Ruby to 3.3.14 and image_processing to 2.3.1.

The README shows how to try a refused commit in a minute.
