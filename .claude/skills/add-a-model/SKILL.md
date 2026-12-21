---
name: add-a-model
description: Add a new model with its database table, rules and tests, starting from this repo's model generator. Use when a change needs a new table, or someone asks for a new model or record type. Not for changing a model that exists.
---

# Add a model

When you finish, the app has a new table, a model that follows `docs/standards/models.md`, and a test that proves each of its rules.

## Before you start

- Read `docs/standards/models.md`, `docs/standards/migrations.md` and `docs/standards/testing.md`.
- Write the acceptance checklist, as `AGENTS.md` says. An agent hook refuses your edits until it has a line.
- Look in `app/models/` for a model that already holds this data. If there is one, change it instead; this skill is only for a new model.
- If the class needs no table, run `bin/rails generate custom:model OrderTotal --plain` with your class's name instead of the command in step 1, and skip steps 2, 4 and 5.

## Steps

1. Run the generator with the model's name and columns, for example:

   ```bash
   bin/rails generate custom:model Payment order:references reference:string paid_on:date
   ```

   It makes the model, its test and the migration. If it stops because a rule it cites does not exist, fix the citation or the standard. Do not write the files by hand: an agent hook refuses a new model or test file that did not come from its generator.
2. Open the migration. Add `null: false` to each column that must always have a value, a unique index to each column whose values must differ, and an index to each other column the app searches by. Then run `bin/rails db:migrate`, which also updates `db/schema.rb`.
3. Open the model. Each blank, a comment that starts with `TODO(generator):`, sits under a line that names the rule it must follow, such as `# Rule: docs/standards/models.md#scopes`. Read that rule, then write the code, or leave it out if this model does not need it. Either way, delete the blank and the commented example under it. Keep the `# Rule:` line above any code you wrote.
4. Add the other side of each association, such as `has_many :payments` in `app/models/order.rb`, with its `dependent:` option. Use `:destroy` when the records mean nothing without the parent, and `:restrict_with_error` when they must be kept, so the parent cannot be deleted. If the task does not say which, ask.
5. Make the fixtures file `test/fixtures/<plural name>.yml`; the generator does not make it. Add two or three invented records. If the model has a scope, include one record it returns and one it leaves out.
6. Fill in the test file the generator made. Each case in it fails until you write it. Write one case for a valid record, one for each validation with a record it refuses, and one for each scope.
7. Test the `dependent:` option from step 4 in the parent's test file, such as `test/models/order_test.rb`.

## How to tell it worked

- `bin/check-generator-todos` exits with 0: no blank is left. The commit hook and CI run it too.
- `bin/standardrb` exits with 0. `bin/standardrb --fix` fixes most of what it reports.
- `bin/rails test test/models` exits with 0. Then run all the tests once, with `bin/rails test`: a new model can break a test elsewhere.
- For each validation, scope and `dependent:` option, a test fails when you take the rule out of the model. Try each one, then put the rule back.

If one of these fails, fix the cause and run it again. Do not delete or weaken a test to make it pass.
