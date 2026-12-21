---
description: Read when you write, plan or review a test, to decide which change needs one, its cases and its tier.
---

# Testing

A starting point for the owner to change: the Rails defaults this app uses, written down as rules.

## Rules

1. Every change of behavior comes with a test that fails without the change and passes with it. A test that passes either way proves nothing.
2. Tests are Minitest with fixtures (`test/fixtures/*.yml`), as Rails generates them. Do not add RSpec or factories.
3. Run the tests with `bin/rails test` (one file: `bin/rails test test/models/x_test.rb`). Read the exit code; never pipe the output.
4. Test each rule once, in the lowest tier that can see it. Two tests that prove the same outcome are one too many.
5. An agent hook or a script in `bin/` has its own test under `test/` (for example `test/hooks/`), so `bin/ci` fails when it breaks.

## Decision points

### Which tier

- A rule of a model (a validation, a scope, a method): a model test in `test/models/`.
- What a request does (status, redirect, what is saved, who may do it): an integration test in `test/integration/`, or a controller test in `test/controllers/`.
- A whole journey that needs a browser, such as one with JavaScript: a system test in `test/system/`. Write one only when no lower tier can see the result. There are none yet; the first one also turns on the `system-tests` step in `config/harness.yml`.

## Example

There is no app code yet. This is the shape of a model test here:

```ruby
require "test_helper"

class ProjectTest < ActiveSupport::TestCase
  test "is invalid without a name" do
    project = Project.new(name: "")

    assert_not project.valid?
    assert_includes project.errors[:name], "can't be blank"
  end
end
```
