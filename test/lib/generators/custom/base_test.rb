require_relative "generator_test_case"
require_relative "../../../../lib/generators/custom/base"

# What `rule` does, shown with four small generators that each write one file.
class BaseGeneratorTest < GeneratorTestCase
  class NoteGenerator < Custom::Generators::Base
    def create_note
      create_file "note.txt", self.class.rules.any? ? cite("scopes") : "no rule"
    end
  end

  class CitesARule < NoteGenerator
    rule "docs/standards/models.md#scopes"
  end

  class CitesAMissingFile < NoteGenerator
    rule "docs/standards/no-such-file.md#scopes"
  end

  class CitesAMissingId < NoteGenerator
    rule "docs/standards/models.md#no-such-rule"
  end

  class CitesNoId < NoteGenerator
    rule "docs/standards/models.md"
  end

  test "a citation that resolves writes the file, and the file shows the citation" do
    self.class.tests CitesARule
    run_generator ["any"]

    assert_equal "Rule: docs/standards/models.md#scopes", content("note.txt")
  end

  test "a generator with no rule writes its file" do
    self.class.tests NoteGenerator
    run_generator ["any"]

    assert_equal "no rule", content("note.txt")
  end

  {
    CitesAMissingFile => ["docs/standards/no-such-file.md#scopes", "docs/standards/no-such-file.md does not exist"],
    CitesAMissingId => ["docs/standards/models.md#no-such-rule", "Its IDs: associations, validations, scopes, callbacks"],
    CitesNoId => ["docs/standards/models.md", "Write it as path#id"]
  }.each do |generator, (citation, reason)|
    test "#{generator.name.demodulize} raises an error that names the citation, and writes nothing" do
      error = assert_raises(Custom::Generators::RuleCitation::NotFound) do
        generator.new(["any"], {}, destination_root: destination_root)
      end

      assert_includes error.message, "\"#{citation}\""
      assert_includes error.message, reason
      assert_empty written_files
    end
  end

  test "the command prints the error and exits with status 1" do
    self.class.tests CitesAMissingId

    assert_includes refused_generator(["any"]), "Rule not found"
    assert_empty written_files
  end

  test "an anchor inside a code block is not a rule" do
    Dir.mktmpdir do |root|
      File.write(File.join(root, "a.md"), "```\n<a name=\"example\"></a>\n```\n<a name=\"real\"></a>\n")

      Custom::Generators::RuleCitation.new("a.md#real", root: root).verify!
      assert_raises(Custom::Generators::RuleCitation::NotFound) do
        Custom::Generators::RuleCitation.new("a.md#example", root: root).verify!
      end
    end
  end
end
