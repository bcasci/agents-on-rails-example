require_relative "generator_test_case"
require_relative "../../../../lib/generators/custom/test_file/test_file_generator"

class TestFileGeneratorTest < GeneratorTestCase
  tests Custom::Generators::TestFileGenerator

  {
    ["Invoice", "--type=model"] => ["test/models/invoice_test.rb", "class InvoiceTest < ActiveSupport::TestCase"],
    ["InvoiceTotal", "--type=plain"] =>
      ["test/models/invoice_total_test.rb", "class InvoiceTotalTest < ActiveSupport::TestCase"],
    ["Orders", "--type=controller"] =>
      ["test/controllers/orders_controller_test.rb", "class OrdersControllerTest < ActionDispatch::IntegrationTest"],
    ["Admin::OrdersController", "--type=controller"] =>
      ["test/controllers/admin/orders_controller_test.rb", "class Admin::OrdersControllerTest < ActionDispatch::IntegrationTest"]
  }.each do |arguments, (path, class_line)|
    test "#{arguments.join(" ")} makes #{path}" do
      run_generator arguments

      assert_equal [path], written_files
      assert_includes content(path), class_line
      assert_includes content(path), "# Rule: docs/standards/testing.md#cases\n"
      # Each case fails until someone writes it.
      assert_equal content(path).scan(/^  test /).size, content(path).scan("# TODO(generator)").size
      assert_equal content(path).scan(/^  test /).size, content(path).scan(/^    flunk /).size
    end
  end

  test "a test file that exists is left alone" do
    run_generator ["Invoice", "--type=model"]
    File.write(File.join(destination_root, "test/models/invoice_test.rb"), "mine")

    assert_includes refused_generator(["Invoice", "--type=model"]), "already exists. Edit that file"
    assert_equal "mine", content("test/models/invoice_test.rb")
  end
end
