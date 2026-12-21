require_relative "../base"

module Custom
  module Generators
    # bin/rails generate custom:linter_rule NoDefaultScope --rule='docs/standards/models.md#scopes'
    #
    # Makes the three parts that every custom linter rule needs, and that are easy to forget: the rule with
    # a citation in its message, its test, and its entry in .rubocop_custom.yml.
    class LinterRuleGenerator < Base
      source_root File.expand_path("templates", __dir__)
      desc "Makes a custom linter rule that cites a standard, its test and its settings"

      SETTINGS = ".rubocop_custom.yml"

      class_option :rule, type: :string, required: true, desc: "The rule it enforces, as path#id"

      def refuse_existing_files
        refuse_existing rule_path
        refuse_existing test_path
      end

      def create_rule
        template "linter_rule.rb.tt", rule_path
      end

      def create_test
        template "linter_rule_test.rb.tt", test_path
      end

      def add_settings
        create_file SETTINGS, "require:\n" unless File.exist?(File.join(destination_root, SETTINGS))
        insert_into_file SETTINGS, "  - ./#{rule_path}\n", after: /^require:\n/
        append_to_file SETTINGS, <<~YAML

          # TODO(generator): describe the rule, and choose the files it applies to.
          Custom/#{class_name}:
            Description: "See #{options[:rule]}"
            Enabled: true
            Severity: error
            Include:
              - "app/**/*.rb"
        YAML
      end

      private

      # The rule comes from the command line, so it is looked up like the ones a generator names itself.
      def rules = super + [options[:rule]]

      def rule_path = "lib/rubocop/cop/custom/#{file_name}.rb"

      def test_path = "test/lib/rubocop/cop/custom/#{file_name}_test.rb"
    end
  end
end
