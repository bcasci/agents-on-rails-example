---
description: Read when you write or change a model, a validation, a scope or a callback, or code that saves a record.
---

# Models

Each rule has an ID, on the line above it, so a generator, a linter rule or a hook can point to it: `docs/standards/models.md#scopes`. Start a new model with `bin/rails generate custom:model`, which cites these rules in the file it makes.

## Rules

<a name="associations"></a>
### An association says what happens to the records it owns

Every `has_many` and `has_one` names its `dependent:` option, such as `dependent: :destroy` or `dependent: :restrict_with_error`. Without it, deleting a record leaves the others pointing at nothing.

<a name="validations"></a>
### What must always be true of the data is a validation

1. Write one validation for each such rule, in the model, so every form, job and import gets the same answer. The database enforces it too where it can: `null: false` for a value that must be present, and a unique index for one that must be unique.
2. Every save runs the validations. Never pass `validate: false`: it skips every validation, also the ones nobody meant to skip. The custom linter rule `Custom/NoValidateFalse` refuses it.
3. When one process may skip one validation, name that process as a context. The validation says `except_on: :import`, and the import saves with `save(context: :import)`. Every other validation still runs.

<a name="scopes"></a>
### A query that has a name is a scope

A controller or a view asks for `Order.recent`; it does not build the query itself. A scope is one line, and its name says what it returns. Never use `default_scope`: it changes every query, also the ones nobody meant to change.

<a name="callbacks"></a>
### A callback changes only its own record

Use a callback to tidy the record's own values, such as removing spaces around a name. Sending mail, calling another service or changing another record goes in a method that the controller or a job calls by name.

## Decision points

### A validation that must run on every save

Do not give it `on: :create` or `on: :update`. A save with a named context skips those validations. For a new record only, use `if: :new_record?`.

## Example

The code below is invented, and is not in this app. It shows the shape of the validation rules above:

```ruby
class Customer < ApplicationRecord
  validates :name, presence: true
  validates :phone, presence: true, except_on: :import
end

customer.save(context: :import) # runs the name rule, skips the phone rule
```
