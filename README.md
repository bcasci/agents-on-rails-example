# Example: agents-on-rails-blueprint applied to Rails

> [!IMPORTANT]
> **Welcome! This repository is an example.** It shows what a Rails repo can look like once
> [agents-on-rails-blueprint](https://github.com/bcasci/agents-on-rails-blueprint) has been applied to it.
> Yours will look different, and that is the idea: you add the last pieces yourself and choose the
> standards and tools that suit your team. When you are ready to start, follow the blueprint.

I'm Brandon Casci. The blueprint comes from [Boswell](https://www.boswell.io), a software company I run by myself, with AI agents. [Here's how I run it](https://www.brandoncasci.com/about.html).

This example was built from blueprint **v0.2.0**, the First stage and most parts of the later stages, on Rails 8.1.

It began as `rails new` plus the First stage of the blueprint, applied by
an AI coding agent (Claude Code) that followed the blueprint's `AGENTS.md`. The commits show each
step in order. It changes when the blueprint does, or for fixes and upgrades, not to add features.

It has one small feature: a page that lists customers, each with the date of its last order, or "No orders
yet". It exists only so that the examples have code to act on. The code is in
[customers_controller.rb](app/controllers/customers_controller.rb), [customer.rb](app/models/customer.rb),
[order.rb](app/models/order.rb) and [index.html.erb](app/views/customers/index.html.erb). To see the page, run
`bin/setup --skip-server`, `bin/rails db:seed` and `bin/dev`, then open http://localhost:3000.

This repository's version matches the blueprint's: tag `v0.2.0` here was built from tag `v0.2.0` there.

## The choices made here

The blueprint leaves these choices to you. This example made them:

| Choice | Used here |
| --- | --- |
| Style checker | StandardRB, with standard-rails |
| Tests | Minitest with fixtures |
| Check for repeated queries | Prosopite, in every test |
| Security scan of the code | Brakeman |
| Security scan of the gems | bundler-audit |
| AI coding agent | Claude Code |
| CI (the checks that run on every pull request) | GitHub Actions |

## What is in it

- `config/harness.yml`: the settings of the checks that steer the agent, in one file. Its `checks` section is the one list of every check, and when each runs (commit, push, CI). Its `owner_files` section can list files that only the owner may merge a change to, this file included. The entries are commented out: off in this example so agents can keep it current. In your own repo, uncomment them so only you can merge changes to these files.
- `bin/checks`: runs the steps of that list for one moment: `bin/checks commit`, `bin/checks push`, `bin/checks ci`.
- `.githooks/pre-commit` and `.githooks/pre-push`: git hooks that call `bin/checks`. `bin/setup` turns them on.
- `config/ci.rb`: Rails' own `bin/ci` reads the `ci` steps of that list. `.github/workflows/ci.yml` runs `bin/ci` on every pull request and every push to `main`.
- `.claude/settings.json` and `.claude/hooks/pre-bash-guard.rb`: an agent hook that refuses shell commands that skip the git hooks (such as `git commit --no-verify`) or read the Rails credentials.
- `test/support/repeated_query_check.rb`: fails every test in which one query runs once per row of a list. To see it, remove `includes(:orders).` from `app/models/customer.rb` and run `bin/rails test test/controllers`.
- `.claude/hooks/pre-edit-acceptance-checklist.rb`: an agent hook that refuses a file edit on a branch until its acceptance checklist, `tmp/changes/<branch>/checklist.md`, has a line.
- `.claude/hooks/stop-until-done.rb`: an agent hook that runs when the agent tries to finish. Its method `done?` is a stub that always lets the agent stop. Real checks are in it as commented code; uncomment them, or write yours, and it sends the agent back while its work is unfinished.
- `CLAUDE.md` and `AGENTS.md`: the instructions the agent reads first. `docs/standards/`: the standards it opens for the kind of change it makes.
- `.github/pull_request_template.md`: the text every pull request starts from. It holds the acceptance checklist, and `.github/review/count-checklist` says whether every line of it is ticked.
- `.github/workflows/review.yml`: runs that script on every pull request and posts the result as the status `review`, beside `ci`. The step where a second agent reviews the code is in the file, commented out, because it needs a credential. Until someone turns it on, the status says that no agent reviewed the code.
- `bin/weekly-cleanup`: looks for tests slower than the limit `slow_test_seconds` in `config/harness.yml` (10 seconds here), and leaves out the approved exceptions. `.github/workflows/weekly-cleanup.yml` runs it every Monday and keeps what it finds in one GitHub issue, which it closes when nothing is left. The step where an agent opens a small pull request is in the workflow, commented out, because it needs a credential.
- `bin/merge`: merges a pull request only when `ci` and `review` both pass on its latest commit, its checklist is finished, it holds the latest `main`, and it changes no file listed under `owner_files` in `config/harness.yml`. A marked place takes your own conditions.
- `bin/check-limits`: fails when a number is past its limit in `config/harness.yml`, and prints a note when a change loosens a limit. Here the number is lines of test per line of code, and its limit is 1.65. Past it, clean up the tests.
- `REVIEW.md`: which problems block a merge, for the agent that reviews a change.
- `VERSION` and `CHANGELOG.md`: the current version and what each version holds. When `VERSION` changes on `main`, `.github/workflows/release.yml` creates the tag and the GitHub release.

## A skill, and instructions for one folder

- [.claude/skills/add-a-model/SKILL.md](.claude/skills/add-a-model/SKILL.md) is a skill: saved steps for a task that repeats. Claude Code shows the agent its description, and loads the steps when someone asks for a new model. It starts from the model generator below, then says how to fill in the blanks and how to tell it worked.
- [app/models/AGENTS.md](app/models/AGENTS.md) is a short checklist for a change in that folder. It points to [models.md](docs/standards/models.md) for the rules. `CLAUDE.md` beside it is a link to it, because Claude Code loads a folder's `CLAUDE.md` when it reads or edits a file there.

## Our own generators

A generator can give the agent a file that already follows your rules. This repo has two, in
[lib/generators/custom/](lib/generators/custom/):

```bash
bin/rails generate custom:model Invoice customer:references total_cents:integer
bin/rails generate custom:test_file Invoice
```

- Each file they make cites the rules it must follow, such as `# Rule: docs/standards/models.md#scopes`, and marks each decision that the agent must still make with `TODO(generator):`.
- A generator looks up its rules before it writes anything. If a rule does not exist, it stops with an error, so the citation gets fixed at once. To see it, change `#scopes` to `#scope` in [model_generator.rb](lib/generators/custom/model/model_generator.rb) and run the first command.
- `bin/check-generator-todos` fails while a mark remains, with its file and line.
- `.claude/hooks/pre-write-generators.rb` refuses a new file that an agent writes by hand when `config/harness.yml` lists its kind under `generators`, and names the generator to run.
- [order.rb](app/models/order.rb) shows a model with every decision made: the rules it follows are still cited, and the sections it does not need are gone.

## Our own linter rules

A linter rule can refuse the mistakes your team cares about, with a message that tells the agent the fix.
This repo has six, as ideas for yours. Five are based on rules in Boswell, the app the blueprint comes from. The
sixth, `Custom/NoDefaultScope`, reuses a ready-made rule of RuboCop.

| Rule | It refuses | Its reason |
| --- | --- | --- |
| [Custom/NoValidateFalse](lib/rubocop/cop/custom/no_validate_false.rb) | `save(validate: false)` | [models.md](docs/standards/models.md) |
| [Custom/NoDefaultScope](lib/rubocop/cop/custom/no_default_scope.rb) | `default_scope` in a model | in the rule's message; no standard repeats it |
| [Custom/NoDataChangeInMigration](lib/rubocop/cop/custom/no_data_change_in_migration.rb) | writing rows in a migration | [migrations.md](docs/standards/migrations.md) |
| [Custom/NoSleepOrSkipInTest](lib/rubocop/cop/custom/no_sleep_or_skip_in_test.rb) | `sleep` and `skip` in a test | [testing.md](docs/standards/testing.md) |
| [custom-no-literal-text](.herb/rules/custom-no-literal-text.mjs) | text typed into a view | [views.md](docs/standards/views.md) |
| [custom-no-conditional-in-output-tag](.herb/rules/custom-no-conditional-in-output-tag.mjs) | `if`, `unless` or `case` in `<%= %>` | [views.md](docs/standards/views.md) |

- The first four check Ruby. StandardRB runs on RuboCop, so they are RuboCop rules ("cops"). `.standard.yml` loads [.rubocop_custom.yml](.rubocop_custom.yml), which lists them and says where each applies.
- The last two check ERB templates. They are rules for [Herb](https://herb-tools.dev), which loads every file in `.herb/rules/` by itself. Its settings are in [.herb.yml](.herb.yml).
- Each rule has a test, in [test/lib/rubocop/](test/lib/rubocop/) or [test/herb/](test/herb/).

### An approved exception

Sometimes the code is right and the rule does not fit. The owner can then let one file break one rule.
This repo has one: [custom_herb_rules_test.rb](test/herb/custom_herb_rules_test.rb) skips its tests on a
machine without Node, and `Custom/NoSleepOrSkipInTest` refuses `skip`. It takes two parts:

- the comment `standard:disable` on that line, which StandardRB obeys;
- an entry under `exceptions` in [config/harness.yml](config/harness.yml), with the reason.

`bin/check-exceptions`, a step of `bin/ci`, fails when the first has no second. To see it, remove the entry and run
`bin/check-exceptions`: it names the file, the line and the rule.

## Try a refused commit in a minute

You need Ruby 3.3.14, Bundler, and Node (`npx` runs Herb).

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
