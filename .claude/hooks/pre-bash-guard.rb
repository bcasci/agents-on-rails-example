#!/usr/bin/env ruby
# frozen_string_literal: true

# Claude Code PreToolUse hook for the Bash tool (registered in .claude/settings.json).
# It reads the command the agent is about to run and refuses it, with exit code 2 and a message on
# standard error, when the command would
#   1. read, decrypt or edit the Rails credentials or their keys (the "secret" check), or
#   2. skip the git hooks: --no-verify (or a shortening from --no-v), git commit -n, or a change of
#      core.hooksPath to anything but .githooks (the "skip" check), or
#   3. do something your own repo refuses (own_refusal, below: this is where you add yours).
# Every other command runs. It reads the command the way the shell does: quotes are removed, and the
# scripts inside bash -c, a heredoc or here-string fed to a shell, $(...), backticks, ( ... ), eval and
# xargs are checked too. When it cannot decide, it refuses.
# The rule and its examples: test/hooks/pre_bash_guard_cases.yml, run by test/hooks/pre_bash_guard_test.rb.

require "json"
require "shellwords"

# The input can hold characters such as "é", and a hook can start with no language set.
Encoding.default_external = Encoding::UTF_8

module PreBashGuard
  SECRET_HELP = "agents may not read, decrypt or edit the Rails credentials or their keys. " \
                "Ask the owner to change them."
  SKIP_HELP = "agents may not skip the git hooks. Run the command again without the skip, " \
              "and fix what the git hook's own message names."

  SECRETS = [
    /credentials:(?:show|edit|diff)/,
    /\.credentials\b/, # Rails.application.credentials, also inside a quoted Ruby snippet
    /master\.key/,
    /config\/[^\s'"]*\.key\b/, # also config/*.key: the shell fills in the * after this check
    /credentials\/[^\s'"]*\.key/,
    /\bkamal\s+secrets\b/, # Kamal, Rails' deploy tool, prints them
    /\.kamal\/secrets/,
    /RAILS_MASTER_KEY/
  ].freeze
  ENCRYPTED = /[^\s'"]*\.yml\.enc\b/
  # git commands that may name the encrypted file: they stage, commit, move or remove it, and print no content.
  ENCRYPTED_OK = %w[add commit mv rm status].freeze

  SHELLS = %w[bash sh zsh dash ksh].freeze
  # Words of the shell that can stand before a command: `if true; then git commit; fi`, `! git push`.
  KEYWORDS = %w[if then elif else while until do ! {].freeze
  # Programs that run the command after them, each with its options that take the next word as their value.
  WRAPPERS = {
    "env" => %w[-u --unset -C --chdir], "command" => [], "builtin" => [], "exec" => %w[-a], "nohup" => [],
    "time" => %w[-f --format -o --output], "nice" => %w[-n --adjustment],
    "sudo" => %w[-u --user -g --group], "timeout" => %w[-k --kill-after -s --signal]
  }.freeze
  HOOKS_DIR = [".githooks", "./.githooks"].freeze
  HOOKS_PATH = /\Acore\.hookspath\z/i
  # git options that come before the subcommand and take the next word as their value.
  GIT_GLOBAL_VALUE = %w[-C -c --git-dir --work-tree --namespace --config-env --exec-path --super-prefix].freeze
  # Options whose value is plain text, per subcommand. A word not listed here is read as an option.
  VALUE_OPTIONS = {
    "commit" => %w[-m --message -F --file -C --reuse-message -c --reedit-message --author --date -t
      --template --fixup --squash --cleanup --trailer --pathspec-from-file],
    "log" => %w[--grep --author --committer -S -G --format --pretty -n --max-count --since --until --skip],
    "tag" => %w[-m --message -F --file -u --local-user],
    "merge" => %w[-m --message -F --file -s --strategy -X --strategy-option],
    "push" => %w[-o --push-option --repo --receive-pack --exec],
    "config" => %w[-f --file --blob --type --default --comment --value]
  }.tap { |h| h["show"] = h["log"] }.freeze
  # Short options of git commit whose value is the rest of the bundle (-uno) or the next word (-m msg).
  COMMIT_SHORT_VALUE = %w[m F C c t].freeze
  COMMIT_SHORT_ATTACHED = %w[u S].freeze

  # `help` says why, and what to do instead. The two built-in checks use the texts above.
  Refusal = Struct.new(:check, :matched, :help)

  # --- Your own refusals ----------------------------------------------------------------------------

  # This is where you do your own enforcement. It gets the words of each command the agent is about to
  # run, one command at a time, with quotes removed: ["bin/rails", "db:drop"]. Return a Refusal to stop
  # the command, or nil to let it run. Add a command here only when an agent has done harm with it, and
  # add a case for it to the test.
  def self.own_refusal(words)
    # A real example. Remove the "# " to use it:
    #
    # if words.first.to_s.end_with?("rails") && words.any? { |word| word.match?(/\Adb:(drop|reset)/) }
    #   return Refusal.new("database", words.join(" "), "agents may not delete the database. " \
    #     "Write a migration, or ask the owner.")
    # end

    nil
  end

  # --- Reading the command the way the shell does ---------------------------------------------------

  # One simple command: its words (quotes removed), and what else runs or is fed with it.
  Command = Struct.new(:words, :scripts, :heredocs, :herestrings, :redirect) do
    def initialize = super([], [], [], [], false)
  end

  class Parser
    def initialize(text)
      @s = text
      @i = 0
      @commands = []
      @pending_heredocs = []
    end

    def parse
      start_command
      @word = nil
      while @i < @s.length
        c = @s[@i]
        case c
        when " ", "\t" then space
        when "\n" then newline
        when ";", "&", "|", "(", ")" then separator
        when "'" then quoted_single
        when '"' then quoted_double
        when "\\" then escaped
        when "`" then backtick
        when "$" then dollar
        when "#" then @word.nil? ? comment : plain(c)
        when "<", ">" then redirect
        else plain(c)
        end
      end
      end_word
      end_command
      @commands.reject { |cmd| cmd.words.empty? && cmd.scripts.empty? && cmd.heredocs.empty? && cmd.herestrings.empty? }
    end

    private

    def space
      end_word
      @i += 1
    end

    def newline
      separator
      read_heredoc_bodies
    end

    def separator
      end_word
      end_command
      @i += 1
    end

    def plain(char)
      append(char)
      @i += 1
    end

    def start_command
      @cmd = Command.new
      @next_word_role = nil
    end

    def end_command
      @commands << @cmd
      start_command
    end

    def append(text)
      (@word ||= +"") << text
    end

    def end_word
      return if @word.nil?

      word = @word
      @word = nil
      role = @next_word_role
      @next_word_role = nil
      case role
      when :heredoc then @pending_heredocs << [@cmd, word, @heredoc_strip]
      when :herestring then @cmd.herestrings << word
      when :redirect then nil
      else @cmd.words << word
      end
    end

    def quoted_single
      close = @s.index("'", @i + 1) || @s.length
      append(@s[@i + 1...close])
      @i = close + 1
    end

    def quoted_double
      @i += 1
      append(+"")
      while @i < @s.length && @s[@i] != '"'
        if @s[@i] == "\\" && @i + 1 < @s.length
          append(@s[@i + 1])
          @i += 2
        elsif @s[@i] == "$" && @s[@i + 1] == "("
          substitution
        elsif @s[@i] == "`"
          backtick
        else
          append(@s[@i])
          @i += 1
        end
      end
      @i += 1
    end

    def escaped
      append(@s[@i + 1]) unless @s[@i + 1] == "\n"
      @i += 2
    end

    def backtick
      close = @i + 1
      close += (@s[close] == "\\") ? 2 : 1 while close < @s.length && @s[close] != "`"
      @cmd.scripts << @s[@i + 1...close]
      append("`...`")
      @i = close + 1
    end

    def dollar
      if @s[@i + 1] == "("
        substitution
      else
        append("$")
        @i += 1
      end
    end

    # $( ... ): the text up to the matching parenthesis, quotes respected, runs as a script.
    def substitution
      depth = 0
      j = @i + 1
      quote = nil
      while j < @s.length
        ch = @s[j]
        if quote
          quote = nil if ch == quote
        elsif ch == "'" || ch == '"'
          quote = ch
        elsif ch == "("
          depth += 1
        elsif ch == ")"
          depth -= 1
          break if depth.zero?
        end
        j += 1
      end
      @cmd.scripts << @s[@i + 2...j]
      append("$(...)")
      @i = j + 1
    end

    def comment
      @i += 1 while @i < @s.length && @s[@i] != "\n"
    end

    def redirect
      @word = nil if @word&.match?(/\A\d+\z/) # a file descriptor, such as the 2 of 2>
      end_word
      if @s[@i, 3] == "<<<"
        @i += 3
        @next_word_role = :herestring
      elsif @s[@i, 2] == "<<"
        @i += 2
        @heredoc_strip = @s[@i] == "-"
        @i += 1 if @heredoc_strip
        @next_word_role = :heredoc
      else
        @cmd.redirect = true if @s[@i] == ">"
        @i += 1
        @i += 1 if [">", "&", "|"].include?(@s[@i])
        if @s[@i - 1] == "&" && @s[@i]&.match?(/[\d-]/) # >&2 or <&-
          @i += 1
        else
          @next_word_role = :redirect
        end
      end
      @i += 1 while [" ", "\t"].include?(@s[@i])
    end

    def read_heredoc_bodies
      @pending_heredocs.each do |cmd, delimiter, strip|
        lines = []
        while @i < @s.length
          eol = @s.index("\n", @i) || @s.length
          line = @s[@i...eol]
          @i = eol + 1
          break if (strip ? line.sub(/\A\t+/, "") : line) == delimiter

          lines << line
        end
        cmd.heredocs << lines.join("\n")
      end
      @pending_heredocs = []
    end
  end

  # --- The two checks --------------------------------------------------------------------------------

  module_function

  def decide(command)
    secret(command) || skip(command)
  end

  def secret(text)
    SECRETS.each do |pattern|
      matched = text[pattern]
      return Refusal.new("secret", matched) if matched
    end
    matched = text[ENCRYPTED]
    return nil unless matched
    return nil if single_git_command_on_encrypted_file?(text)

    Refusal.new("secret", matched)
  end

  def single_git_command_on_encrypted_file?(text)
    commands = Parser.new(text).parse
    return false unless commands.size == 1

    cmd = commands.first
    return false if cmd.redirect || cmd.scripts.any? || cmd.heredocs.any? || cmd.herestrings.any?

    words = cmd.words
    words.first == "git" && ENCRYPTED_OK.include?(git_subcommand(words.drop(1)).first)
  end

  def skip(text, depth = 0)
    raise ArgumentError, "the command nests scripts more than 10 deep" if depth > 10

    Parser.new(text).parse.each do |cmd|
      found = cmd.scripts.lazy.filter_map { |script| skip(script, depth + 1) }.first ||
        check_words(cmd.words, cmd, depth)
      return found if found
    end
    nil
  end

  def check_words(words, cmd, depth)
    words.each do |word|
      if word.match?(/\AGIT_CONFIG_(?:KEY_\d+|PARAMETERS)=.*core\.hookspath/im)
        return Refusal.new("skip", word)
      end
    end

    words = program_words(words)
    program = File.basename(words.first.to_s)
    args = words.drop(1)
    own = own_refusal(words)
    return own if own

    case program
    when "git" then check_git(args)
    when "eval" then skip(args.join(" "), depth + 1)
    when "xargs" then check_words(xargs_command(args), cmd, depth)
    when *SHELLS then check_shell(args, cmd, depth)
    end
  end

  # Drops what stands before the program: shell keywords, NAME=value words, and wrappers such as env,
  # nohup or timeout, with their options.
  def program_words(words)
    words = words.dup
    loop do
      if KEYWORDS.include?(words.first) || words.first.to_s.match?(/\A[A-Za-z_][A-Za-z0-9_]*=/)
        words.shift
      elsif WRAPPERS.key?(File.basename(words.first.to_s))
        wrapper = File.basename(words.shift)
        while words.first&.start_with?("-")
          words.shift if WRAPPERS[wrapper].include?(words.shift)
        end
        words.shift if wrapper == "timeout" # the time limit
      else
        return words
      end
    end
  end

  def xargs_command(args)
    rest = args.dup
    while (word = rest.first)&.start_with?("-")
      rest.shift
      rest.shift if %w[-I -n -L -P -d -E -s -a].include?(word)
    end
    rest
  end

  def check_shell(args, cmd, depth)
    option_words = args.take_while { |w| w.start_with?("-") }
    if option_words.any? { |w| w.match?(/\A-[a-z]*c[a-z]*\z/) }
      script = args[option_words.size]
      return script && skip(script, depth + 1)
    end
    return nil if args.size > option_words.size # a script file: its text is not in the command

    (cmd.heredocs + cmd.herestrings).lazy.filter_map { |body| skip(body, depth + 1) }.first
  end

  # --- git -------------------------------------------------------------------------------------------

  # Returns [subcommand, its arguments, refusal from a global option or nil].
  def git_subcommand(args)
    i = 0
    refusal = nil
    while i < args.size && args[i].start_with?("-")
      option, value = args[i].split("=", 2)
      if GIT_GLOBAL_VALUE.include?(option) && value.nil?
        value = args[i + 1].to_s
        i += 1
      end
      refusal ||= config_refusal(value.to_s, option) if %w[-c --config-env].include?(option)
      refusal ||= no_verify_refusal(args[i]) if args[i].start_with?("--no-v")
      i += 1
    end
    [args[i], args.drop(i + 1), refusal]
  end

  # git -c key=value or --config-env key=ENVVAR: refuse any change of core.hooksPath but to .githooks.
  def config_refusal(setting, option)
    key, value = setting.split("=", 2)
    return nil unless key.to_s.match?(HOOKS_PATH)
    return nil if option == "-c" && HOOKS_DIR.include?(value)

    Refusal.new("skip", "#{option} #{setting}")
  end

  def no_verify_refusal(word)
    option = word.split("=", 2).first
    return nil unless option.length >= 6 && "--no-verify".start_with?(option)

    Refusal.new("skip", word)
  end

  def check_git(args)
    subcommand, rest, refusal = git_subcommand(args)
    return refusal if refusal
    return nil if subcommand.nil? || subcommand == "grep"
    return check_git_config(rest) if subcommand == "config"

    value_options = VALUE_OPTIONS.fetch(subcommand, %w[-m --message -F --file])
    i = 0
    while i < rest.size
      word = rest[i]
      break if word == "--"

      if word.start_with?("--")
        found = no_verify_refusal(word)
        return found if found

        i += 1 if value_options.include?(word) # --message text: the next word is plain text
      elsif word.start_with?("-") && word.length > 1
        if subcommand == "commit"
          found, takes_next = commit_short_bundle(word)
          return found if found

          i += 1 if takes_next
        elsif value_options.include?(word)
          i += 1
        end
      end
      i += 1
    end
    nil
  end

  # Reads a bundle of git commit short options, such as -an, -nm or -uno.
  # Returns [refusal or nil, whether the next word is this bundle's value].
  def commit_short_bundle(word)
    chars = word[1..].chars
    chars.each_with_index do |ch, index|
      return [Refusal.new("skip", "git commit #{word}"), false] if ch == "n"
      return [nil, false] if COMMIT_SHORT_ATTACHED.include?(ch)
      return [nil, index == chars.size - 1] if COMMIT_SHORT_VALUE.include?(ch)
    end
    [nil, false]
  end

  # git config: a read is allowed, and so is setting core.hooksPath to .githooks. Any other set,
  # unset or removal of core.hooksPath (or of the whole core section) is refused.
  def check_git_config(rest)
    positional = []
    flags = []
    i = 0
    while i < rest.size
      word = rest[i]
      if word.start_with?("-")
        option = word.split("=", 2).first
        flags << option
        i += 1 if VALUE_OPTIONS["config"].include?(word)
      else
        positional << word
      end
      i += 1
    end
    positional.shift if positional.first == "set"
    action = positional.first
    if %w[unset remove-section rename-section].include?(action)
      positional.shift
      flags << "--#{action}"
    end
    key, value = positional
    removing_section = (flags & %w[--remove-section --rename-section]).any? && key.to_s.casecmp?("core")
    return Refusal.new("skip", "git config #{rest.join(" ")}") if removing_section
    return nil unless key.to_s.match?(HOOKS_PATH)
    return Refusal.new("skip", "git config #{rest.join(" ")}") if (flags & %w[--unset --unset-all]).any?
    return nil if value.nil? # a read
    return nil if HOOKS_DIR.include?(value)

    Refusal.new("skip", "git config #{rest.join(" ")}")
  end
end

def refuse(message)
  warn message
  exit 2
end

begin
  input = JSON.parse($stdin.read)
  command = input.dig("tool_input", "command")
  raise ArgumentError, "no tool_input.command in the hook input" unless command.is_a?(String)

  refusal = PreBashGuard.decide(command)
  exit 0 unless refusal

  help = refusal.help || ((refusal.check == "secret") ? PreBashGuard::SECRET_HELP : PreBashGuard::SKIP_HELP)
  refuse("#{refusal.check}-guard: #{help} Matched: `#{refusal.matched.strip}`")
rescue => e
  refuse("unsafe-command-guard: the hook could not check this command (#{e.class}: #{e.message}), " \
         "so it refused it. Run a simpler command, or ask the owner to fix .claude/hooks/pre-bash-guard.rb.")
end
