require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require "yaml"

# Tests the custom Herb rules in .herb/rules/. It writes small ERB files to a temporary folder with this
# repo's .herb.yml and rules, and runs Herb there once, because each start of npx takes about a second.
# It needs Node, and the network the first time npx fetches Herb.
class CustomHerbRulesTest < Minitest::Test
  ROOT = File.expand_path("../..", __dir__)
  HERB = "@herb-tools/linter@#{YAML.load_file(File.join(ROOT, ".herb.yml")).fetch("version")}"

  NODE = system("npx", "--version", out: File::NULL)

  CONDITIONAL = "custom-no-conditional-in-output-tag"
  TEXT = "custom-no-literal-text"

  # Each file's name, its code, and the custom rules that must refuse it.
  FILES = {
    "if" => [%(<%= if paid then t(".paid") else t(".open") end %>), [CONDITIONAL]],
    "unless" => [%(<%= unless paid then t(".open") end %>), [CONDITIONAL]],
    "case_over_lines" => [%(<%== case status\n  when 1 then t(".paid")\n  end %>), [CONDITIONAL]],
    "if_statement" => [%(<% if paid %>\n  <p><%= t(".paid") %></p>\n<% end %>), []],
    "ternary" => [%(<%= paid ? t(".paid") : t(".open") %>), []],
    "trailing_if" => [%(<%= render "receipt" if paid %>), []],

    "heading" => ["<h1>Customers</h1>", [TEXT]],
    "text_beside_a_tag" => [%(<p>Total: <%= total %></p>), [TEXT]],
    "allowed_word_in_a_sentence" => ["<p>Welcome to Proofapp</p>", [TEXT]],
    "allowed_word" => ["<p>&copy; 2026 Proofapp</p>", []],
    "translated" => [%(<h1><%= t(".title") %></h1>), []],
    "numbers_and_signs" => ["<p>12 / 3 &mdash; 50%</p>", []],
    "comment" => ["<%# The list of customers %>", []]
  }.freeze

  def self.offenses
    @offenses ||= Dir.mktmpdir do |dir|
      FileUtils.cp_r([".herb", ".herb.yml"].map { |path| File.join(ROOT, path) }, dir)
      views = File.join(dir, "app/views/examples")
      FileUtils.mkdir_p(views)
      FILES.each { |name, (code, _)| File.write(File.join(views, "#{name}.html.erb"), "#{code}\n") }

      out, err, _status = Open3.capture3("npx", "--yes", HERB, "--json", chdir: dir)
      raise "Herb did not run: #{err}#{out}" unless out.start_with?("{")

      JSON.parse(out).fetch("offenses").select { |offense| offense["code"].start_with?("custom-") }
        .group_by { |offense| File.basename(offense["filename"], ".html.erb") }
    end
  end

  # Someone without Node can still run the other tests. In config/harness.yml, `exceptions` approves this
  # skip, and `bin/check-exceptions` fails once its end date has passed.
  def setup
    skip "Install Node to run the tests of the Herb rules" unless NODE # standard:disable Custom/NoSleepOrSkipInTest
  end

  FILES.each do |name, (_, rules)|
    define_method(:"test_#{name}_is_#{rules.empty? ? "accepted" : "refused"}") do
      assert_equal rules, self.class.offenses.fetch(name, []).map { |offense| offense.fetch("code") }
    end
  end

  def test_each_refusal_stops_the_run_and_names_the_fix_and_the_document
    found = self.class.offenses.values.flatten

    assert_equal ["error"], found.map { |offense| offense.fetch("severity") }.uniq
    found.each { |offense| assert_includes offense["message"], "docs/standards/views.md" }
    assert_includes self.class.offenses.fetch("if").first["message"], "app/helpers/"
    assert_includes self.class.offenses.fetch("heading").first["message"], %(Move the text "Customers" to config/locales/)
  end
end
