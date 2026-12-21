require_relative "generator_test_case"
require "yaml"
require_relative "../../../../lib/generators/custom/linter_rule/linter_rule_generator"

class LinterRuleGeneratorTest < GeneratorTestCase
  tests Custom::Generators::LinterRuleGenerator

  RULE = "docs/standards/models.md#scopes"
  FILES = [
    ".rubocop_custom.yml",
    "lib/rubocop/cop/custom/no_default_scope.rb",
    "test/lib/rubocop/cop/custom/no_default_scope_test.rb"
  ].freeze

  test "makes the rule, its test and its settings, with the citation in each" do
    run_generator ["NoDefaultScope", "--rule=#{RULE}"]

    assert_equal FILES, written_files
    FILES.each { |path| assert_includes content(path), RULE }
  end

  test "keeps the settings of the rules that are already there" do
    File.write(File.join(destination_root, ".rubocop_custom.yml"), <<~YAML)
      require:
        - ./lib/rubocop/cop/custom/no_validate_false.rb

      Custom/NoValidateFalse:
        Enabled: true
    YAML
    run_generator ["NoDefaultScope", "--rule=#{RULE}"]

    settings = YAML.safe_load(content(".rubocop_custom.yml"))
    assert_equal %w[no_default_scope no_validate_false], settings["require"].map { |path| File.basename(path, ".rb") }.sort
    assert_equal %w[Custom/NoDefaultScope Custom/NoValidateFalse require], settings.keys.sort
  end

  test "a rule that does not exist raises an error that names it, and writes nothing" do
    message = refused_generator(["NoDefaultScope", "--rule=docs/standards/models.md#no-such-rule"])

    assert_includes message, "docs/standards/models.md#no-such-rule"
    assert_empty written_files
  end
end
