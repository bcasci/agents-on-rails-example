require_relative "../base"

module Custom
  module Generators
    # bin/rails generate custom:test_file Order --type=model
    # bin/rails generate custom:test_file Orders --type=controller
    #
    # Starts the test file of one class, with a marked blank for each case to decide. Each blank fails
    # until someone writes the case. To cover another type of class, add it to TYPES with a template.
    class TestFileGenerator < Base
      source_root File.expand_path("templates", __dir__)
      desc "Starts the test file of one class, with a marked blank for each case to decide"

      TYPES = {
        "model" => {folder: "test/models", suffix: ""},
        "plain" => {folder: "test/models", suffix: ""},
        "controller" => {folder: "test/controllers", suffix: "_controller"}
      }.freeze

      class_option :type, type: :string, required: true, enum: TYPES.keys, desc: "The kind of class to test"

      rule "docs/standards/testing.md#cases"
      rule "docs/standards/testing.md#one-owner"

      def create_test
        refuse_existing test_path
        template "#{options[:type]}_test.rb.tt", test_path
      end

      private

      def type = TYPES.fetch(options[:type])

      # OrdersController and Orders both give orders_controller.
      def tested_file = file_name.delete_suffix(type[:suffix]) + type[:suffix]

      def tested_class = [*class_path, tested_file].map(&:camelize).join("::")

      def test_path = File.join(type[:folder], class_path, "#{tested_file}_test.rb")
    end
  end
end
