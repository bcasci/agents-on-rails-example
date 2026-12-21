require "test_helper"

# Proves that the check is on: each test here runs inside the scan that RepeatedQueryCheck started.
class RepeatedQueryCheckTest < ActiveSupport::TestCase
  test "a query that runs once per row is caught, and the message names it and a fix" do
    Customer.find_each { |customer| customer.orders.to_a }

    error = assert_raises(Prosopite::NPlusOneQueriesError) { Prosopite.finish }
    assert_includes error.message, 'SELECT "orders".* FROM "orders" WHERE "orders"."customer_id" ='
    assert_includes error.message, "Customer.includes(:orders)"
  end

  test "the same data loaded in one query is accepted" do
    Customer.includes(:orders).find_each { |customer| customer.orders.to_a }

    assert_nothing_raised { Prosopite.finish }
  end

  test "fixtures named in a test are accepted, although each is loaded with its own query" do
    customers(:ada, :ben)

    assert_nothing_raised { Prosopite.finish }
  end
end
