require_relative "../../custom_cop_test_case"

class NoDefaultScopeTest < CustomCopTestCase
  RULE = RuboCop::Cop::Custom::NoDefaultScope
  MODEL = "app/models/customer.rb"

  def test_it_refuses_a_default_scope_and_names_the_fix
    assert_refused RULE, MODEL, "class Customer < ApplicationRecord\n  default_scope { order(:name) }\nend\n",
      "Write a named scope"
  end

  def test_it_accepts_a_named_scope
    assert_accepted RULE, MODEL, "class Customer < ApplicationRecord\n  scope :by_name, -> { order(:name) }\nend\n"
  end
end
