require "test_helper"

class CustomersControllerTest < ActionDispatch::IntegrationTest
  test "shows the date of a customer's last order" do
    get customers_url

    assert_response :success
    assert_select "##{dom_id(customers(:ada))} td", text: "March 05, 2026"
    assert_select "##{dom_id(customers(:ben))} td", text: "April 20, 2026"
  end

  test "shows No orders yet for a customer without orders" do
    get customers_url

    assert_select "##{dom_id(customers(:no_orders))} td", text: "No orders yet"
  end

  test "loads the orders of every customer in one query" do
    assert_queries_match(/FROM "orders"/, count: 1) { get customers_url }
  end

  private

  def dom_id(record) = ActionView::RecordIdentifier.dom_id(record)
end
