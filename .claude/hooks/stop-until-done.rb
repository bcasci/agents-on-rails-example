#!/usr/bin/env ruby
# frozen_string_literal: true

# Sends the agent back to work when it tries to finish and its change is not done. Claude Code runs it
# each time the agent tries to finish (Stop; registered in .claude/settings.json).
#
# A starter: copy it to .claude/hooks/stop-until-done.rb and fill in one method, `done?`. The rest
# works as it is: the exit codes, the message, the limit on repeats and the recorded blocker. The rule
# it follows is RULE.md in the blueprint's folder examples/agent-hooks/cannot-stop-until-done/.
#
# Exit: 0 lets the agent stop. 2 sends it back, and it reads the message on standard error.
# When the hook cannot decide, it lets the agent stop: a refusal it cannot explain would hold the agent
# in a loop. So never register it with `|| exit 2`.

require "json"
require "open3"

# The checklist holds characters such as "—", and a hook can start with no language set.
Encoding.default_external = Encoding::UTF_8

class StopHook
  # SET FOR YOUR REPO: how many times in a row the same refusal is given on the same commit. The last
  # one asks the agent to report what stops it. After that, the agent may stop.
  MOST_REPEATS = 3

  # SET FOR YOUR REPO: background commands that never end by themselves, so waiting for them is no
  # reason to stop. While any other background work runs, the agent may stop: its end wakes the agent.
  NEVER_ENDS = %r{\bbin/dev\b|\brails s(erver)?\b|\btail -f\b}

  # THIS IS WHERE YOU DO YOUR ENFORCEMENT. Return true when the change is done. When it is not, return
  # unfinished("<what is unfinished, and what to do next>"), and the agent goes back to work.
  #
  # This is a stub. It always returns true, because only you can say what "done" means in your repo.
  # The three examples below are real checks. Uncomment the ones you want, and keep their order: the
  # agent hears about the first unfinished item only.
  def done?
    # Example: no uncommitted work
    # files = run("git", "status", "--porcelain", "--untracked-files=all").to_s.lines.map { |line| line[3..].strip }
    # return unfinished("Commit or remove the uncommitted changes: #{files.join(", ")}.") if files.any?

    # Example: every line of the acceptance checklist is ticked, each with its proof after a dash (—)
    # lines = File.read(checklist_path).scrub.scan(/^[ \t]*[-*] \[[ xX]\].*$/)
    # ticked, unticked = lines.partition { |line| line.match?(/\[[xX]\]/) }
    # unproven = ticked.reject { |line| line.match?(/ — \S/) }
    # missing = if unticked.any? then "#{unticked.size} unticked line#{"s" if unticked.size > 1}"
    # elsif ticked.empty? then "nothing ticked"
    # elsif unproven.any? then "no proof after a dash (—) in \"#{unproven.first.strip}\""
    # end
    # return unfinished("The acceptance checklist is not finished: #{missing}. Tick each line with its proof, or record the blocker.") if missing

    # Example: the latest commit is on an open pull request, and no status failed (needs the gh command, signed in)
    # pull_request = JSON.parse(run("gh", "pr", "view", "--json", "state,headRefOid,statusCheckRollup") || "null")
    # return unfinished("Push the branch and open the pull request.") if pull_request.nil?
    # return true if pull_request["state"] == "MERGED"
    # return unfinished("The pull request is closed: reopen it, or record the blocker.") if pull_request["state"] == "CLOSED"
    # return unfinished("Push: your latest commit is not on the pull request.") if pull_request["headRefOid"] != latest_commit
    # failed = pull_request["statusCheckRollup"].find { |status| %w[FAILURE ERROR TIMED_OUT].include?(status["conclusion"] || status["state"]) }
    # return unfinished("#{failed["name"] || failed["context"]} failed: fix what it reports, commit, and push.") if failed

    true
  end

  def initialize(input)
    @input = input
  end

  # The message that sends the agent back, or nil when it may stop.
  def refusal
    @root = run("git", "rev-parse", "--show-toplevel", chdir: @input.fetch("cwd", Dir.pwd))
    return unless @root && working_on_a_change? && !other_work_running?
    return if done? || File.exist?(blocker_path)

    times = count_refusal
    return if times > MOST_REPEATS

    message = @unfinished || "The change is not done."
    if times == MOST_REPEATS
      message = "Stuck: this step was refused #{in_words(times)} times with no new commit: #{message} " \
                "Report what you tried and what stops you, record it as a blocker, then stop."
    end
    "#{message}\n(A blocker is a problem only a person can solve. To record one, write it in " \
      "#{blocker_path.delete_prefix("#{@root}/")}. Delete that file when it is solved.)"
  end

  private

  def unfinished(message)
    @unfinished = message
    false
  end

  # The checklist file marks the change: the agent writes it before its first edit
  # (pre-edit-acceptance-checklist.rb reads the same file). A session that only answers a question has none.
  def working_on_a_change?
    !branch.nil? && File.exist?(checklist_path)
  end

  def other_work_running?
    @input.fetch("background_tasks", []).any? { |task| !task["command"].to_s.match?(NEVER_ENDS) }
  end

  # How many times in a row this refusal was given with no new commit, this time included.
  def count_refusal
    path = File.join(change_folder, "last-refusal.json")
    refusal = {"message" => @unfinished, "commit" => latest_commit}
    last = File.exist?(path) ? JSON.parse(File.read(path)) : {}
    repeated = @input["stop_hook_active"] && last.slice("message", "commit") == refusal
    times = repeated ? last["times"] + 1 : 1
    File.write(path, JSON.generate(refusal.merge("times" => times)))
    times
  end

  def in_words(number) = {2 => "two", 3 => "three", 4 => "four", 5 => "five"}.fetch(number, number)

  def change_folder = File.join(@root, "tmp/changes", branch)

  def checklist_path = File.join(change_folder, "checklist.md")

  def blocker_path = File.join(change_folder, "blocker.md")

  def branch = @branch ||= run("git", "symbolic-ref", "--short", "-q", "HEAD")

  def latest_commit = run("git", "rev-parse", "HEAD")

  # The output of a command run at the top of the repo, or nil when the command fails.
  def run(*command, chdir: @root)
    out, _error, status = Open3.capture3(*command, chdir: chdir)
    out.chomp if status.success?
  end
end

begin
  message = StopHook.new(JSON.parse($stdin.read)).refusal
rescue StandardError, ScriptError => e
  # Exit code 1 lets the agent stop, and Claude Code shows the person the error.
  warn "The stop hook could not check the work (#{e.class}: #{e.message}), so it let the agent stop."
  exit 1
end

if message
  warn message
  exit 2
end
