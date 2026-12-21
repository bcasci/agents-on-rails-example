# Fails every test in which one query runs again and again from the same place, such as once per row of
# a list (an "N+1 query"). The failure lists the query, the line that ran it and a likely fix, so an
# agent that reads it can load the data in one query. test/test_helper.rb includes this module.
#
# It uses Prosopite (https://github.com/charkost/prosopite), a gem that watches the SQL of Active Record.
require "prosopite"

Prosopite.raise = true # fail the test; without this line the report only goes to log/test.log

# customers(:ada, :ben) in a test loads each fixture with its own query. That is Rails' fixture helper, not
# the app, so the check ignores the queries it makes.
Prosopite.allow_stack_paths = ["active_record/test_fixtures.rb"]

module RepeatedQueryCheck
  extend ActiveSupport::Concern

  included do
    setup { Prosopite.scan("#{self.class}##{name}") }
    teardown { Prosopite.finish }
  end

  # Set for your repo. Each of these is a setting of Prosopite; put the ones you need under Prosopite.raise.
  #
  #   Prosopite.min_n_queries = 3                 # accept a query that runs twice
  #   Prosopite.todo_file = "test/n1_todo.yml"    # accept the ones an older app already has; its README says how
end
