require_relative "agent_hook_test_case"

# Tests the stop hook as it is here, with the stub `done?` that returns true, and with other answers in
# its place. The blueprint's test/stop_hook_test.rb runs all 20 cases of the rule through the same script.
class StopUntilDoneTest < AgentHookTestCase
  HOOK = SETTINGS.dig("hooks", "Stop", 0)
  FILE = ".claude/hooks/stop-until-done.rb"
  SOURCE = Rails.root.join(FILE).read

  setup { write CHECKLIST, "- [ ] The page lists the customers\n" }

  def try_to_finish(again: false)
    run_hook(HOOK, {hook_event_name: "Stop", cwd: @repo, stop_hook_active: again, background_tasks: []})
  end

  # Replaces the stub's last line, `true`.
  def done_returns(code)
    write FILE, SOURCE.sub(/^    true\n  end/, "    #{code}\n  end")
  end

  test "the stub lets the agent stop, even with an unticked line" do
    assert_allowed try_to_finish
  end

  test "a done? that says no sends the agent back three times, then lets it stop" do
    done_returns 'unfinished("Run the seeds.")'
    assert_refused try_to_finish, "Run the seeds."
    assert_refused try_to_finish(again: true), "Run the seeds."
    assert_refused try_to_finish(again: true), "Stuck: this step was refused three times"
    assert_allowed try_to_finish(again: true)
  end

  test "input that cannot be read lets the agent stop" do
    done_returns "false"
    code, stderr = run_hook(HOOK, "not json")
    assert_equal 1, code
    assert_includes stderr, "let the agent stop"
  end

  test "the commented checklist check works when uncommented" do
    write FILE, SOURCE.sub(/^    # Example: every line .*\n((?:    # .*\n)+)/) { $1.gsub(/^    # /, "    ") }
    assert_refused try_to_finish, "The acceptance checklist is not finished: 1 unticked line."

    write CHECKLIST, "- [x] The page lists the customers — test/controllers/customers_controller_test.rb\n"
    assert_allowed try_to_finish
  end
end
