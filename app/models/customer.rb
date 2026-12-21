class Customer < ApplicationRecord
  # Rule: docs/standards/models.md#associations
  has_many :orders, dependent: :destroy

  # Rule: docs/standards/models.md#validations
  validates :name, presence: true

  # Rule: docs/standards/models.md#scopes
  scope :by_name_with_orders, -> { includes(:orders).order(:name) }

  # nil when the customer has no orders. It reads the loaded orders, so a page that lists customers
  # loads them once, with by_name_with_orders. orders.maximum(:placed_on) would query for every customer.
  def last_order_on
    orders.map(&:placed_on).max
  end
end
