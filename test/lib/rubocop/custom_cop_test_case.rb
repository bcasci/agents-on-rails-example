require "minitest/autorun"
require "rubocop"

# The base class for the test of a custom linter rule. It runs one rule on a piece of code, as if the
# code were in the file at `path`, with the settings in .rubocop_custom.yml. So a test also proves
# which files the rule applies to.
class CustomCopTestCase < Minitest::Test
  CONFIG = RuboCop::ConfigLoader.load_file(File.expand_path("../../../.rubocop_custom.yml", __dir__))

  # Returns one [line number, message] pair for each problem the rule finds.
  def problems(rule, path, code)
    file = File.join(CONFIG.base_dir_for_path_parameters, path)
    source = RuboCop::ProcessedSource.new(code, 3.3, file)
    raise "The test's code does not parse:\n#{code}" unless source.valid_syntax?

    team = RuboCop::Cop::Team.new([rule.new(CONFIG)], CONFIG, raise_error: true)
    team.investigate(source).offenses.map { |offense| [offense.line, offense.message] }
  end

  def assert_refused(rule, path, code, message)
    found = problems(rule, path, code)
    assert_equal 1, found.size, "expected one problem in #{path}:\n#{code}"
    assert_includes found.first.last, message
  end

  def assert_accepted(rule, path, code)
    assert_empty problems(rule, path, code), "expected no problem in #{path}:\n#{code}"
  end
end
