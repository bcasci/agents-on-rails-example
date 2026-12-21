---
description: Read when you write a migration, or change data that is already in the database.
---

# Migrations

## Rules

1. A migration changes the schema: tables, columns and indexes. It never writes rows. A data change inside a migration can stop a deploy halfway, and it breaks later, when the model it uses has changed. The custom linter rule `Custom/NoDataChangeInMigration` refuses it.
2. A change to existing rows is a one-time rake task in `lib/tasks/`, run after the migration. Write it so that a second run changes nothing. Delete it when it has run everywhere.

## Decision points

### A new column that must not be empty

Use three changes: add the column, which may be empty; run the task that fills it; then add `null: false` in a second migration. When one fixed value suits every row, one migration with `default:` and `null: false` is enough.

## Example

The code below is invented, and is not in this app. It shows the shape of the rules above:

```ruby
# lib/tasks/data.rake
namespace :data do
  desc "Give every customer without a status the status active. Delete after it has run in production."
  task fill_customer_status: :environment do
    Customer.where(status: nil).in_batches.update_all(status: "active")
  end
end
```
