#!/usr/bin/env ruby
# frozen_string_literal: true

# Refuses a file edit while the acceptance checklist of the change has no line yet, and tells the
# agent where to write it. Claude Code runs it before each tool that writes a file (PreToolUse;
# registered in .claude/settings.json).
#
# A starter: copy it to .claude/hooks/pre-edit-acceptance-checklist.rb, then set the three parts
# marked SET FOR YOUR REPO. The rule it follows is RULE.md in the blueprint's folder
# examples/agent-hooks/acceptance-checklist-first/, and cases.yml there has example inputs.
#
# Exit: 0 allows the edit. 2 refuses it, and the agent reads the message on standard error.
# When the hook cannot decide, it refuses.

require "json"
require "open3"

# The checklist holds characters such as "—", and a hook can start with no language set.
Encoding.default_external = Encoding::UTF_8

class AcceptanceChecklistHook
  # A checkbox, ticked or not, after an optional indent: "- [ ] result" or "* [x] result".
  CHECKBOX_LINE = /^[ \t]*[-*] \[[ xX]\].*$/

  # SET FOR YOUR REPO: when is a change in progress? Here, on every branch but these.
  BRANCHES_WITHOUT_A_CHANGE = %w[main master].freeze

  # SET FOR YOUR REPO: where is the checklist stored? Here, in a folder per branch under tmp/, which
  # Rails apps keep out of git. The stop hook (stop-until-done.rb) reads the same file.
  def checklist_path
    "tmp/changes/#{branch}/checklist.md"
  end

  # SET FOR YOUR REPO: this is where you require your own lines. Each text returned here must appear
  # in a checkbox line of every checklist. An empty list requires only that the checklist has a line.
  def required_lines
    [
      # "Tests cover each result above",
      # "The pull request has a screenshot of each page that changed"
    ]
  end

  def initialize(input)
    @cwd = input.fetch("cwd", Dir.pwd)
    tool_input = input.fetch("tool_input")
    file = tool_input["file_path"] || tool_input["notebook_path"]
    raise ArgumentError, "the input names no file" if file.to_s.empty?

    @file = real_path(File.expand_path(file, @cwd))
  end

  # The message of the refusal, or nil when the edit may go ahead.
  def refusal
    return unless root && change_in_progress?
    return if @file == real_path(File.join(root, checklist_path)) # the checklist itself
    return unless @file.start_with?("#{root}/")

    lines = checklist.scan(CHECKBOX_LINE)
    if lines.empty?
      return "Write the acceptance checklist first: one line per result this change must deliver, " \
             "as \"- [ ] <result>\", in #{checklist_path}. Then edit the code.\n" \
             "Example line: - [ ] The customers page shows \"No orders yet\" for a customer with no order"
    end

    missing = required_lines.find { |text| lines.none? { |line| line.include?(text) } }
    "Add this line to the acceptance checklist in #{checklist_path}: \"- [ ] #{missing}\". Then edit the code." if missing
  end

  private

  def change_in_progress?
    # With no branch, such as in the middle of a rebase, there is no change to name.
    !branch.empty? && !BRANCHES_WITHOUT_A_CHANGE.include?(branch)
  end

  def checklist
    path = File.join(root, checklist_path)
    File.exist?(path) ? File.read(path).scrub : ""
  end

  def branch
    @branch ||= git("symbolic-ref", "--short", "-q", "HEAD").first
  end

  # The top folder of the repo, or nil outside a git repo.
  def root
    return @root if defined?(@root)

    out, error, status = git("rev-parse", "--show-toplevel")
    raise "git failed: #{error}" unless status.success? || error.include?("not a git repository")

    @root = status.success? ? File.realpath(out) : nil
  end

  def git(*arguments)
    out, error, status = Open3.capture3({"LC_ALL" => "C"}, "git", *arguments, chdir: @cwd)
    [out.strip, error.strip, status]
  end

  # Follows links in the part of the path that exists, so a linked folder cannot hide a file of the repo.
  def real_path(path)
    return File.realpath(path) if File.exist?(path)

    parent = File.dirname(path)
    (parent == path) ? path : File.join(real_path(parent), File.basename(path))
  end
end

begin
  message = AcceptanceChecklistHook.new(JSON.parse($stdin.read)).refusal
rescue => e
  message = "The acceptance checklist hook could not check this edit (#{e.class}: #{e.message}), so it " \
            "refused it. Ask the owner to fix .claude/hooks/pre-edit-acceptance-checklist.rb."
end

if message
  warn message
  exit 2
end
