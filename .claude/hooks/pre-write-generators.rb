#!/usr/bin/env ruby
# frozen_string_literal: true

# Claude Code PreToolUse hook for the tools that write files (registered in .claude/settings.json).
# It refuses a new file, with exit code 2 and a message on standard error, when the file's path matches
# an entry in the `generators` section of config/harness.yml. The message names the generator to run.
#
# These pass: a file that already exists, a path that matches no entry, and a file outside this repo.
# A generator runs as a shell command, so this hook never sees the files it makes. For the same reason,
# it does not see a file that the agent writes with a shell command such as `cat > file`.
#
# When the list cannot be read, it refuses every new file in the repo and says why, because it cannot tell
# which ones need a generator. A harness file with no `generators` section lists nothing, so all pass.

require "date"
require "json"
require "open3"
require "yaml"

# The input can hold characters such as "é", and a hook can start with no language set.
Encoding.default_external = Encoding::UTF_8

module PreWriteGenerators
  LIST = "config/harness.yml"
  KEYS = %w[name paths generator why].freeze

  module_function

  # Returns the refusal message, or nil when the write may go ahead.
  def refusal(input)
    path = input.dig("tool_input", "file_path").to_s
    raise ArgumentError, "no tool_input.file_path in the hook input" if path.empty?

    path = File.expand_path(path, input["cwd"] || Dir.pwd)
    return nil if File.exist?(path)

    root, file = place_in_repo(path)
    return nil if root.nil? || file == LIST # writing the list again is how a missing one gets fixed

    entry = entries(root).find { |candidate| candidate["paths"].any? { |glob| File.fnmatch?(glob, file, File::FNM_PATHNAME) } }
    entry && <<~MESSAGE
      generator-guard: a new #{entry["name"]} starts from its generator, not from a hand-written file (#{file}).
      Run: #{entry["generator"]}
      Why: #{entry["why"].strip}
      Then edit the file it makes. The list of these files is the `generators` section of #{LIST}.
    MESSAGE
  end

  # The root of the checkout that will hold the file, and the file's path from there. Returns nil for a
  # file outside this repo. Another worktree of this repo counts as this repo.
  def place_in_repo(path)
    folder = File.dirname(path)
    folder = File.dirname(folder) until File.directory?(folder)
    root, repo = git_folders(folder)
    return nil if root.nil? || repo != git_folders(ENV.fetch("CLAUDE_PROJECT_DIR", Dir.pwd)).last

    real_path = path.sub(folder, File.realpath(folder)) # git names the root without symbolic links
    [root, real_path.delete_prefix("#{root}/")]
  end

  def git_folders(folder)
    output, _error, status = Open3.capture3("git", "rev-parse", "--path-format=absolute", "--show-toplevel",
      "--git-common-dir", chdir: folder)
    status.success? ? output.lines(chomp: true) : []
  end

  def entries(root)
    harness = YAML.safe_load_file(File.join(root, LIST), permitted_classes: [Date])
    raise ArgumentError, "#{LIST} is not a list of sections" unless harness.is_a?(Hash)

    list = harness["generators"] || []
    raise ArgumentError, "the `generators` section is not a list" unless list.is_a?(Array)

    list.each do |entry|
      valid = entry.is_a?(Hash) && KEYS.all? { |key| entry[key] } && entry["paths"].is_a?(Array)
      raise ArgumentError, "a `generators` entry needs #{KEYS.join(", ")}: #{entry.inspect}" unless valid
    end
  end
end

begin
  message = PreWriteGenerators.refusal(JSON.parse($stdin.read))
rescue => e
  message = "generator-guard: the hook could not decide whether this new file needs a generator " \
            "(#{e.class}: #{e.message}), so it refused it. Ask the owner to fix #{PreWriteGenerators::LIST} or the hook."
end
exit 0 unless message

warn message
exit 2
