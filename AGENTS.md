# Example: agents-on-rails-blueprint applied to Rails

**This repo is an example, not an application to build on.** It shows what applying
[agents-on-rails-blueprint](https://github.com/bcasci/agents-on-rails-blueprint) to a new Rails 8.1 repo might look
like. `README.md` names the blueprint version. The Rails module in the code is named `Proofapp`.

- It has one small feature, a page that lists customers with the date of their last order. It exists only so that the examples (tests, linter rules, generators) have code to act on.
- Do not add any other product feature. Change this repo to match a new blueprint version, to fix a fault, or to upgrade Ruby or a gem.
- When a check, a hook or a rule here should work differently, change the blueprint first, then this repo.
- If you are setting up another Rails repo, do not copy this one. Follow the blueprint's `AGENTS.md`, and choose standards and tools that suit that repo.

Stack: Rails 8.1 on Ruby 3.3, SQLite, with Solid Queue (jobs), Solid Cache and Solid Cable on SQLite too.
Server-rendered HTML with Propshaft; no JavaScript bundler, no Turbo or Stimulus yet. Tests are Minitest
with fixtures. Style is StandardRB with standard-rails (not RuboCop's Rails omakase config).
Authorization will use Pundit; it is not installed yet.

```bash
bin/dev                    # start the app (bin/rails server)
bin/ci                     # the CI run: every check, the command CI runs; the list is in config/harness.yml.
                           # Run it to repeat a CI failure. Each step's findings are in tmp/checks/<step>.*
bin/checks ci NAME         # repeat only the CI step NAME that failed
bin/rails test             # the tests; run them directly, never piped (| tail, | head): pass or fail is the exit code
bin/standardrb --fix       # fix style automatically
bin/setup --skip-server    # install gems, turn on the git hooks, set up the database (bin/rails db:prepare)
```

## Every change

- Before your first edit on a branch, write its acceptance checklist in `tmp/changes/<branch>/checklist.md`: one line per result the change must deliver, as `- [ ] <result>`. An agent hook refuses other edits until it has a line. Tick a line when its result is delivered, with the proof after a dash: `- [x] <result> — <test file and test name, or a command and its output>`. Copy the list into the pull request, between the two marker comments of `.github/pull_request_template.md`. Use that template for the description: GitHub adds it only on its website.
- Before you design or write code, read `docs/standards/INDEX.md` and open each standard the change touches.
- Build it the Rails way. A design that needs a workaround of the framework is wrong; change the design.
- Start a new model, test file or linter rule with its generator: `bin/rails generate custom:model <Name> <field:type ...>`, `custom:test_file <Name> --type=model`, `custom:linter_rule <Name> --rule=<path#id>`. Each file it makes names the rules to follow and marks each decision with `TODO(generator):`. Make every decision and delete its mark; `bin/check-generator-todos` lists the ones left.
- When a change has several separate tasks, start one `coder` agent (`.claude/agents/coder.md`) for each, one after another in this checkout. Give it in its prompt the task, the checklist lines it delivers, the files to start from, what earlier tasks did and what it may not touch: it cannot see your conversation. You write the checklist, tick the lines from its report, review, push and open the pull request. Write a small change yourself.
- Create a migration with `bin/rails g migration <Name>`. Never type a version.
- While you work, run the tests of what you changed (`bin/rails test <file>`). The commit and push hooks run their steps of the `checks` section of `config/harness.yml`. CI runs every check on each push to a pull request; when a step fails there, repeat it here with `bin/checks ci NAME` (or `bin/ci`), fix it and push again.
- CI posts two statuses on a pull request: `ci` (every check) and `review` (every line of the acceptance checklist is ticked). Editing the description runs the count again. No agent reviews the code there yet, so your own review counts.
- Before you push, review your own change against `REVIEW.md` and fix what blocks.
- The git hooks in `.githooks/` run the commit and push steps of `config/harness.yml`. Never skip them: fix what they report. An agent hook refuses `--no-verify`, `git commit -n` and changes of `core.hooksPath`.
- A weekly job lists slow tests and expired exceptions in one open issue, "Weekly cleanup". Fix the cause of a finding in its own pull request. Never skip or delete a test to clear one.
- Merge only through `bin/merge <pull request number> <sha of its latest commit>`. It refuses, and says why, while `ci` or `review` has not passed or the branch is behind `main`. Never merge with `gh pr merge`, `gh api` or GitHub's button.
- `config/harness.yml` holds the settings of these checks. Its `owner_files` section lists the rule files, itself and this file included. Propose a change to one of them, such as a new check, in its own pull request; only the owner merges it.
- When `bin/check-limits` fails, improve the number. Never raise the limit. When the number got better, it prints the tighter limit you may propose.
- Our own linter rules are in `lib/rubocop/cop/custom/` (Ruby) and `.herb/rules/` (ERB). When one refuses your code, read the standard its message names and change the code. Never switch a rule off with a `standard:disable`, `rubocop:disable` or `herb:disable` comment. If the code is right and the rule does not fit, propose an entry under `exceptions` in `config/harness.yml`, with a reason and an end date; the owner decides. The `exceptions` step fails in CI for a comment without an entry, and again after the end date.
- Never read, print or edit the Rails credentials or their keys (`config/master.key`, `RAILS_MASTER_KEY`, `credentials:show`). Ask the owner. An agent hook refuses these commands.
- No rule for private data is set yet: this repo stores no real customer data; the customers in the fixtures and seeds are invented. The owner adds that rule with the first model that holds it.

## Releases

The file `VERSION` holds the current version. On every push to `main`, `.github/workflows/release.yml` reads it. If that version has no git tag yet, the workflow waits for CI to pass on that commit, then creates the tag and the GitHub release. Never create a tag or a release by hand.

- This repo releases the same version number as [agents-on-rails-blueprint](https://github.com/bcasci/agents-on-rails-blueprint), and it releases first. "Releasing a version" in the blueprint's `docs/agents/maintain-this-repo.md` says when to release and how to pick the number.
- The release pull request changes `VERSION`, changes the blueprint version the README names, and moves the entries under `## [Unreleased]` in `CHANGELOG.md` to a new heading such as `## [0.2.0] - 2027-01-15`. Those entries become the release notes.
- After the merge, read the result of the `release` workflow and confirm that the release exists.
