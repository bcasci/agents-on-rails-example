require "test_helper"
require "json"
require "open3"
require "tmpdir"

# What the tests of the hooks that read git share: a throwaway repo on the branch "my-branch", and a way
# to run a hook as Claude Code does, with its command from .claude/settings.json and JSON on standard input.
class AgentHookTestCase < ActiveSupport::TestCase
  SETTINGS = JSON.parse(Rails.root.join(".claude/settings.json").read)
  CHECKLIST = "tmp/changes/my-branch/checklist.md"

  setup do
    @dir = File.realpath(Dir.mktmpdir("agent-hook"))
    @repo = File.join(@dir, "repo")
    FileUtils.mkdir_p(File.join(@repo, ".claude"))
    FileUtils.cp_r(Rails.root.join(".claude/hooks"), File.join(@repo, ".claude"))
    git "init", "-q", "-b", "main"
    git "-c", "user.name=Test", "-c", "user.email=test@example.com", "commit", "-q", "--allow-empty", "-m", "Start"
    git "checkout", "-q", "-b", "my-branch"
  end

  teardown { FileUtils.remove_entry(@dir) }

  # Returns the exit code and what the hook wrote to standard error.
  def run_hook(registration, stdin)
    stdin = JSON.generate(stdin) unless stdin.is_a?(String)
    _stdout, stderr, status = Open3.capture3({"CLAUDE_PROJECT_DIR" => @repo}, "bash", "-c",
      registration.dig("hooks", 0, "command"), stdin_data: stdin, chdir: @dir)
    [status.exitstatus, stderr]
  end

  def assert_allowed(result) = assert_equal([0, ""], result)

  def assert_refused(result, message)
    code, stderr = result
    assert_equal 2, code, "expected a refusal, got exit #{code}: #{stderr}"
    assert_includes stderr, message
  end

  def write(relative, content)
    path = File.join(@repo, relative)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
  end

  def git(*arguments)
    output, status = Open3.capture2e("git", *arguments, chdir: @repo)
    assert_predicate status, :success?, "git #{arguments.join(" ")} failed: #{output}"
  end
end
