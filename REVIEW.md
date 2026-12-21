# Review instructions

Who reads this: an agent that reviews a change here, its own before a push or another agent's pull request.

## What blocks a merge

Only a blocking finding stops the merge. Report every place the change breaks a rule, each with the rule it breaks, not one example. A finding blocks when the change causes one of these:

- a bug the change introduces, such as a broken boundary case or a migration that loses data;
- a result that contradicts the issue or a line of the acceptance checklist;
- a behavior change with no test, or with a test that passes without the change (`docs/standards/testing.md`, rule 1);
- a new product feature: this repo is an example, and it has the one feature `AGENTS.md` names;
- a loosened check: a step, a limit, an exception or a hook that lets something through that it refused before, unless the description says that the owner asked for it;
- a claim in the README, the changelog or a comment that the code does not bear out;
- a broken rule in `docs/standards/`.

Everything else is a suggestion: wording, naming, style, and a refactor the reviewer merely prefers. A suggestion never blocks.

There is no rule for permission checks yet, because no page needs a login. The first page that does brings one: a controller action with no Pundit authorization blocks.

## Always check

- The change matches the blueprint. Something that should work differently changes in [agents-on-rails-blueprint](https://github.com/bcasci/agents-on-rails-blueprint) first.
- No real person's data is in the fixtures, the seeds or the tests.

## Judge against the requirements

The requirements are the issue the pull request closes, which is often in the blueprint's repo, and the acceptance checklist in the pull request description. A choice the requirements leave open does not block.

## Do not report

- What the checks already catch: the linters and scanners listed in `config/harness.yml`, and failing tests.
- A problem on a line the change did not touch, unless a page of the app reaches it. Say that it is outside the change; it does not block.
- A decision recorded in the pull request description, unless the code no longer matches it.

## Evidence

Each finding about behavior cites the file and line it rests on, not a guess from a name. Quote the line that could disprove the finding too.
