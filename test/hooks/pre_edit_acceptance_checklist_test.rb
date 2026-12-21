require_relative "agent_hook_test_case"
require "yaml"

# Runs every case in pre_edit_acceptance_checklist_cases.yml through the hook.
class PreEditAcceptanceChecklistTest < AgentHookTestCase
  CASES = YAML.load_file(File.expand_path("pre_edit_acceptance_checklist_cases.yml", __dir__)).fetch("cases")
  HOOK = SETTINGS.dig("hooks", "PreToolUse").find { |entry| entry["matcher"].include?("Edit") }

  def edit(path, tool: "Edit", cwd: @repo)
    # Claude Code runs the hook only for the tools its matcher names.
    return [0, ""] unless tool.match?(/\A(?:#{HOOK["matcher"]})\z/)

    key = (tool == "NotebookEdit") ? :notebook_path : :file_path
    run_hook(HOOK, {hook_event_name: "PreToolUse", tool_name: tool, cwd: cwd, tool_input: {key => path}})
  end

  CASES.each do |example|
    test "#{example.fetch("name")}: #{example.dig("expected", "decision")}" do
      input = example.fetch("input")
      git "checkout", "-q", "main" unless input["change_in_progress"]
      write CHECKLIST, input["checklist"] if input["checklist"]

      result = edit(input["path"], tool: input["tool"], cwd: (input["in_git_repo"] == false) ? @dir : @repo)
      if example.dig("expected", "decision") == "refuse"
        assert_refused result, example.dig("expected", "message").sub("<path of the checklist file>", CHECKLIST)
        assert_match(/^Example line: - \[ \] \S+/, result.last)
      else
        assert_allowed result
      end
    end
  end

  test "input that cannot be read is refused, not let through" do
    assert_refused run_hook(HOOK, "not json"), "could not check this edit"
    assert_refused run_hook(HOOK, "{}"), "could not check this edit"
  end

  test "a hook that crashes before its first line is refused" do
    write ".claude/hooks/pre-edit-acceptance-checklist.rb", "def broken(\n"
    assert_equal 2, edit("app/models/customer.rb").first
  end
end
