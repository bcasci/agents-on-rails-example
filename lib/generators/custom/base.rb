require "rails/generators"
require "rails/generators/named_base"
require_relative "rule_citation"

module Custom
  module Generators
    # The base class of this repo's generators. It adds one optional method to Rails' own class: `rule`.
    #
    #   class ModelGenerator < Base
    #     rule "docs/standards/models.md#scopes"
    #   end
    #
    # Every rule is looked up before the generator writes its first file. When a citation points to a
    # document or an ID that does not exist, the generator raises an error and writes nothing, so someone
    # fixes the citation at once. A generator that calls no `rule` works the same as any Rails generator.
    #
    # A template shows a rule with <%= cite "scopes" %>, which writes "Rule: docs/standards/models.md#scopes".
    # It marks each decision it leaves open with a comment that starts with TODO(generator) and a colon.
    # bin/check-generator-todos fails while one of those comments remains.
    class Base < Rails::Generators::NamedBase
      # The root of the repo, where every citation's path starts.
      REPO = File.expand_path("../../..", __dir__)

      class_attribute :rules, default: [], instance_accessor: false

      def self.rule(citation)
        self.rules += [citation]
      end

      # Makes the command exit with status 1 after an error, so an agent sees that it failed.
      def self.exit_on_failure? = true

      def initialize(*)
        super
        verify_rules unless behavior == :revoke # `bin/rails destroy` needs no rule
      end

      private

      # Override this to add a rule that comes from an option (see LinterRuleGenerator).
      def rules = self.class.rules

      def verify_rules
        rules.each { |citation| RuleCitation.new(citation, root: REPO).verify! }
      end

      def cite(id)
        citation = rules.find { |rule| rule.end_with?("##{id}") }
        raise ArgumentError, "#{self.class} cites \"#{id}\" in a template. Add its `rule` line." unless citation

        "Rule: #{citation}"
      end

      def refuse_existing(path)
        return unless behavior == :invoke && File.exist?(File.join(destination_root, path))

        raise Thor::Error, "#{path} already exists. Edit that file; a generator only starts a new one."
      end
    end
  end
end
