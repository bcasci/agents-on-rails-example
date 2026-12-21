require_relative "generator_test_case"
require_relative "../../../../lib/generators/custom/model/model_generator"
require_relative "../../../../lib/generators/custom/linter_rule/linter_rule_generator"

# What the generators make works in this app as it is: the migration runs, the model loads and saves,
# and the linter accepts every file. The migration runs inside the test's transaction, so it is undone.
class GeneratedCodeTest < GeneratorTestCase
  test "the migration runs, and the model loads and saves a record" do
    self.class.tests Custom::Generators::ModelGenerator
    run_generator %w[GeneratedInvoice customer:references total_cents:integer]

    load generated("db/migrate/*_create_generated_invoices.rb")
    ActiveRecord::Migration.suppress_messages { CreateGeneratedInvoices.new.migrate(:up) }
    load generated("app/models/generated_invoice.rb")

    assert_predicate GeneratedInvoice.new(customer: customers(:ada), total_cents: 500).tap(&:save!), :persisted?
    assert_not GeneratedInvoice.new.valid?, "belongs_to must require a customer"
  end

  # Its model has its own name: the test above leaves GeneratedInvoice loaded, and a generator refuses a
  # name in use.
  test "the linter accepts every Ruby file the generators make" do
    self.class.tests Custom::Generators::ModelGenerator
    run_generator %w[GeneratedReceipt customer:references total_cents:integer]
    run_generator %w[GeneratedTotal --plain]
    self.class.tests Custom::Generators::LinterRuleGenerator
    run_generator %w[NoDefaultScope --rule=docs/standards/models.md#scopes]

    files = written_files.grep(/\.rb\z/)
    assert_equal 7, files.size
    files.each do |path|
      output, status = Open3.capture2e("bin/standardrb", "--stdin", path, stdin_data: content(path), chdir: Rails.root.to_s)
      assert_predicate status, :success?, "#{path}: #{output}"
    end
  end

  private

  def generated(pattern) = Dir.glob(File.join(destination_root, pattern)).sole
end
