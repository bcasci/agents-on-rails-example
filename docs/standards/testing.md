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
6. A test never calls `sleep`. A sleep makes the suite slow, and the test still fails on a slow day. Wait for the result itself, such as `assert_text "Saved", wait: 5`, or move the clock with `travel`. The custom linter rule `Custom/NoSleepOrSkipInTest` refuses it.
7. A test is never skipped. A skipped test proves nothing, and nobody turns it back on. Fix the test or the code it tests; if the behavior is gone, delete the test. The same linter rule refuses `skip`.
8. A custom linter rule has a test: a Ruby rule in `test/lib/rubocop/cop/custom/`, an ERB rule in `test/herb/`. The test gives it code it must refuse and code it must accept.
9. A test fails when one query runs once per row of a list. `test/support/repeated_query_check.rb` checks this in every test. Load the data in one query, as the failure suggests, usually with `includes`. Never pause the check or remove it from a test.
10. The test of a page that lists records has at least two of them, each with its related records. With one, no query repeats, and rule 9 finds nothing.

## Rules with an ID

The test file generator, `bin/rails generate custom:test_file`, cites these two in the files it makes.

<a name="cases"></a>
### One test for each result that a caller can tell apart

Test one value that a rule accepts and one that it refuses. For a limit, test the value on each side of it. A third value on the same side proves nothing new.

<a name="one-owner"></a>
### Each rule is tested once, in the test file of the class that decides it

A model's validation is tested in the model's test file. The controller's test only shows what the visitor gets when the model refuses.

## Decision points

### Which tier

- A rule of a model (a validation, a scope, a method): a model test in `test/models/`.
- What a request does (status, redirect, what is saved, who may do it): an integration test in `test/integration/`, or a controller test in `test/controllers/`.
- A whole journey that needs a browser, such as one with JavaScript: a system test in `test/system/`. Write one only when no lower tier can see the result. There are none yet; the first one also turns on the `system-tests` step in `config/harness.yml`.

## Example

The code below is invented, and is not in this app. It shows the shape of a model test here:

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
