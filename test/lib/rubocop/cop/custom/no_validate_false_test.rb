require_relative "../../custom_cop_test_case"

class NoValidateFalseTest < CustomCopTestCase
  RULE = RuboCop::Cop::Custom::NoValidateFalse
  MODEL = "app/models/customer.rb"

  def test_refuses_a_save_that_skips_the_validations
    [
      "customer.save(validate: false)",
      "customer.save!(touch: false, validate: false)",
      "customer&.save(validate: false)",
      "save(validate: false)"
    ].each { |code| assert_refused RULE, MODEL, code, "docs/standards/models.md" }
  end

  def test_accepts_a_save_that_runs_the_validations
    ["customer.save", "customer.save(context: :import)", "customer.save!(validate: true)"].each do |code|
      assert_accepted RULE, MODEL, code
    end
  end

  def test_applies_to_app_and_lib_only
    code = "customer.save(validate: false)"

    assert_refused RULE, "lib/tasks/import.rake", code, "except_on: :import"
    assert_accepted RULE, "test/models/customer_test.rb", code
  end
end
