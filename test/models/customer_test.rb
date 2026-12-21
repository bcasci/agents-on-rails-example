require "test_helper"

class CustomerTest < ActiveSupport::TestCase
  test "is invalid without a name" do
    customer = Customer.new(name: "")

    assert_not customer.valid?
    assert_includes customer.errors[:name], "can't be blank"
  end

  test "the last order date is the latest date, whatever the order of the orders" do
    assert_equal Date.new(2026, 3, 5), customers(:ada).last_order_on
  end

  test "a customer without orders has no last order date" do
    assert_nil customers(:no_orders).last_order_on
  end
end
