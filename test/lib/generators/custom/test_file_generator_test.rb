require_relative "generator_test_case"
require_relative "../../../../lib/generators/custom/test_file/test_file_generator"

class TestFileGeneratorTest < GeneratorTestCase
  tests Custom::Generators::TestFileGenerator

  {
    "Invoice" => ["test/models/invoice_test.rb", "class InvoiceTest < ActiveSupport::TestCase"],
    "Billing::Invoice" => ["test/models/billing/invoice_test.rb", "class Billing::InvoiceTest < ActiveSupport::TestCase"]
  }.each do |name, (path, class_line)|
    test "#{name} makes #{path}" do
      run_generator [name]

      assert_equal [path], written_files
      assert_includes content(path), class_line
      assert_includes content(path), "# Rule: docs/standards/testing.md#cases\n"
      # Each case fails until someone writes it.
      assert_equal content(path).scan(/^  test /).size, content(path).scan("# TODO(generator)").size
      assert_equal content(path).scan(/^  test /).size, content(path).scan(/^    flunk /).size
    end
  end

  test "a test file that exists is left alone" do
    run_generator ["Invoice"]
    File.write(File.join(destination_root, "test/models/invoice_test.rb"), "mine")

    assert_includes refused_generator(["Invoice"]), "already exists. Edit that file"
    assert_equal "mine", content("test/models/invoice_test.rb")
  end
end
