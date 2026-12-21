class CustomersController < ApplicationController
  def index
    @customers = Customer.by_name_with_orders
  end
end
