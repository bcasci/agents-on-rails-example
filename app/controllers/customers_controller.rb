class CustomersController < ApplicationController
  def index
    @customers = Customer.includes(:orders).order(:name)
  end
end
