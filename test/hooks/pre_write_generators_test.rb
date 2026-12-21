require "test_helper"
require "json"
require "open3"
require "tmpdir"

# Runs the hook the way Claude Code runs it: the PreToolUse command from .claude/settings.json, with the
# tool's JSON on standard input. Each test has its own small repo, with its own config/harness.yml.
class PreWriteGeneratorsTest < ActiveSupport::TestCase
  SETTINGS = JSON.parse(Rails.root.join(".claude/settings.json").read)
  HOOK = SETTINGS.dig("hooks", "PreToolUse").flat_map { |entry| entry["hooks"] }.map { |hook| hook["command"] }
    .find { |command| command.include?("pre-write-generators.rb") }
  HARNESS = <<~YAML
    generators:
      - name: model
        paths: [app/models/*.rb]
        generator: bin/rails generate custom:model <Name> <field:type ...>
        why: It cites the rules a model must follow.
  YAML

  setup do
    @repo = File.realpath(Dir.mktmpdir("pre-write-generators"))
    FileUtils.mkdir_p([File.join(@repo, ".claude/hooks"), File.join(@repo, "config"), File.join(@repo, "app/models")])
    FileUtils.cp(Rails.root.join(".claude/hooks/pre-write-generators.rb"), File.join(@repo, ".claude/hooks"))
    system("git", "init", "--quiet", @repo, exception: true)
    harness HARNESS
  end

  teardown { FileUtils.remove_entry(@repo) }

  test "a new file on the list is refused, with the generator and the reason" do
    message, status = write_file("app/models/order.rb")

    assert_equal 2, status
    assert_includes message, "Run: bin/rails generate custom:model <Name> <field:type ...>"
    assert_includes message, "Why: It cites the rules a model must follow."
  end

  test "a file that exists passes, and so does a new file that matches nothing" do
    File.write(File.join(@repo, "app/models/order.rb"), "")

    assert_equal ["", 0], write_file("app/models/order.rb")
    assert_equal ["", 0], write_file("app/models/concerns/dated.rb")
  end

  test "this repo's own list refuses a new model and a new test file, and names their generators" do
    harness Rails.root.join("config/harness.yml").read

    {
      "app/models/invoice.rb" => "custom:model",
      "test/models/invoice_test.rb" => "custom:test_file",
      "test/controllers/invoices_controller_test.rb" => "custom:test_file"
    }.each do |path, generator|
      message, status = write_file(path)

      assert_equal 2, status, path
      assert_includes message, "Run: bin/rails generate #{generator} "
    end
  end

  test "a harness file with no generators section lists nothing" do
    harness "checks: []\n"

    assert_equal ["", 0], write_file("app/models/order.rb")
  end

  test "a list that cannot be read refuses every new file and says why" do
    {"generators: [" => "SyntaxError", "generators: [{name: model}]" => "needs name, paths, generator, why"}.each do |text, reason|
      harness text
      message, status = write_file("app/jobs/order_job.rb")

      assert_equal 2, status
      assert_includes message, reason
    end
  end

  test "characters beyond ASCII are read, also with no language set" do
    input = {tool_name: "Write", tool_input: {file_path: "app/jobs/order_job.rb", content: "# Café"}, cwd: @repo}

    assert_equal ["", 0], run_hook(JSON.generate(input))
  end

  test "input that is not JSON is refused" do
    assert_equal 2, run_hook("not json").last
  end

  private

  def harness(text) = File.write(File.join(@repo, "config/harness.yml"), text)

  def write_file(path) = run_hook(JSON.generate(tool_name: "Write", tool_input: {file_path: path}, cwd: @repo))

  def run_hook(stdin)
    _output, error, status = Open3.capture3({"CLAUDE_PROJECT_DIR" => @repo, "LC_ALL" => "C"}, "bash", "-c", HOOK, stdin_data: stdin, chdir: @repo)
    [error, status.exitstatus]
  end
end
