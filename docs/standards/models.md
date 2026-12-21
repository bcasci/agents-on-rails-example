---
description: Read when you write or change a model, a validation, or code that saves a record.
---

# Models

## Rules

1. Every save runs the validations. Never pass `validate: false`: it skips every validation, also the ones nobody meant to skip. The custom linter rule `Custom/NoValidateFalse` refuses it.
2. When one process may skip one validation, name that process as a context. The validation says `except_on: :import`, and the import saves with `save(context: :import)`. Every other validation still runs.

## Decision points

### A validation that must run on every save

Do not give it `on: :create` or `on: :update`. A save with a named context skips those validations. For a new record only, use `if: :new_record?`.

## Example

The code below is invented, and is not in this app. It shows the shape of the rules above:

```ruby
class Customer < ApplicationRecord
  validates :name, presence: true
  validates :phone, presence: true, except_on: :import
end

customer.save(context: :import) # runs the name rule, skips the phone rule
```
