# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

# Invented customers for the example page. Running this twice changes nothing.
{
  "Ada Example" => ["2026-01-10", "2026-03-05"],
  "Ben Example" => ["2026-04-20"],
  "Cleo Example" => []
}.each do |name, dates|
  customer = Customer.find_or_create_by!(name: name)
  dates.each { |date| customer.orders.find_or_create_by!(placed_on: date) }
end
