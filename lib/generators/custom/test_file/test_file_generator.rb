require_relative "../base"

module Custom
  module Generators
    # bin/rails generate custom:test_file Order
    #
    # Starts the test file of one model, with a marked blank for each case to decide. Each blank fails
    # until someone writes the case.
    class TestFileGenerator < Base
      source_root File.expand_path("templates", __dir__)
      desc "Starts the test file of one model, with a marked blank for each case to decide"

      rule "docs/standards/testing.md#cases"
      rule "docs/standards/testing.md#one-owner"

      def create_test
        refuse_existing test_path
        template "model_test.rb.tt", test_path
      end

      private

      def test_path = File.join("test/models", class_path, "#{file_name}_test.rb")
    end
  end
end
