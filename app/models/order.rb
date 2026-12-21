class Order < ApplicationRecord
  belongs_to :customer

  validates :placed_on, presence: true
end
