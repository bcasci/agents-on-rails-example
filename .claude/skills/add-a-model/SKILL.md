---
name: add-a-model
description: Add a new model with its database table, rules and tests, starting from this repo's model generator. Use when a change needs a new table, or someone asks for a new model or record type. Not for changing a model that exists.
---

# Add a model

When you finish, the app has a new table, a model that follows `docs/standards/models.md`, and a test that proves each of its rules.

## Before you start

- Read `docs/standards/models.md` and `docs/standards/testing.md`.
- Look in `app/models/` for a model that already holds this data. If there is one, change it instead; this skill is only for a new model.

## Steps

1. Run the generator with the model's name and columns, for example:

   ```bash
   bin/rails generate custom:model Invoice customer:references number:string
   ```

   It makes the model, its test and the migration. If it stops because a rule it cites does not exist, fix the citation or the standard. Do not write the files by hand.
2. Open the migration. Add `null: false` to each column that must always have a value, and an index to each column the app searches by. Then run `bin/rails db:migrate`.
3. Open the model. Each blank, a comment that starts with `TODO(generator):`, sits under the rule it must follow. Read that rule, then write the code or delete the blank if this model does not need it. Delete the `TODO(generator):` line either way.
4. Add the other side of each association, such as `has_many :invoices` in `app/models/customer.rb`. Say what happens to the records when the parent is deleted.
5. Put realistic records in the fixtures file `test/fixtures/<plural name>.yml`.
6. Fill in the test: for each validation, a record it refuses and a record it accepts; for each scope, a record it returns and one it leaves out.

## How to tell it worked

- `bin/check-generator-todos` exits with 0: no blank is left.
- `bin/rails test test/models` exits with 0.
- `bin/standardrb` exits with 0.
- Each new test fails when you take away the rule it tests. Try it once for each rule, then put the rule back.

If one of these fails, fix the cause and run it again. Do not delete or weaken a test to make it pass.
