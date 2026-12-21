class Order < ApplicationRecord
  # Rule: docs/standards/models.md#associations
  belongs_to :customer

  # Rule: docs/standards/models.md#validations
  validates :placed_on, presence: true
end
