require "test_helper"

class OrderTest < ActiveSupport::TestCase
  # Rule: docs/standards/testing.md#cases
  test "is invalid without the date it was placed on" do
    order = Order.new(customer: customers(:ada), placed_on: nil)

    assert_not order.valid?
    assert_includes order.errors[:placed_on], "can't be blank"
  end
end
