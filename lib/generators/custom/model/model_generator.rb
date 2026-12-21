require_relative "../base"
require_relative "../test_file/test_file_generator"

module Custom
  module Generators
    # bin/rails generate custom:model Order customer:references total_cents:integer
    #
    # Makes the model, with the rules it must follow and a marked blank for each decision, its test file,
    # and its migration. Rails' own generator makes the migration.
    #
    # bin/rails generate custom:model OrderTotal --plain
    #
    # Makes a plain Ruby class in app/models/, for a rule that has no table of its own, and its test file.
    class ModelGenerator < Base
      source_root File.expand_path("templates", __dir__)
      desc "Makes a model with its rules and marked blanks, its test file and its migration"

      argument :attributes, type: :array, default: [], banner: "field:type field:type"

      class_option :plain, type: :boolean, default: false, desc: "A plain Ruby class, with no table"

      rule "docs/standards/models.md#associations"
      rule "docs/standards/models.md#validations"
      rule "docs/standards/models.md#scopes"
      rule "docs/standards/models.md#callbacks"

      # Rails runs the public methods in order. The checks come first, so an error leaves no file behind.
      def refuse_existing_files
        refuse_existing model_path
      end

      check_class_collision # Rails' own check that no other class has this name

      def create_test_file
        invoke TestFileGenerator, [name], type: options[:plain] ? "plain" : "model"
      end

      def create_model
        template options[:plain] ? "plain_class.rb.tt" : "model.rb.tt", model_path
      end

      def create_migration
        return if options[:plain]

        invoke "active_record:migration", ["create_#{plural_file_name}", *attributes.map(&:to_s)], timestamps: true
      end

      private

      # The model generator also starts a test file, so a broken rule there must stop it too.
      def rules = super + TestFileGenerator.rules

      def model_path = File.join("app/models", class_path, "#{file_name}.rb")

      def references = attributes.select(&:reference?)

      # A column for the example lines in the template.
      def example_column = attributes.reject(&:reference?).first&.name || "name"
    end
  end
end
