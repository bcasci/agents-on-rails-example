# A stand-in for GitHub: a `gh` command on PATH that answers `gh api PATH` from a folder of JSON files
# and writes down every call that would change something. The tests of what calls GitHub
# (test/review/, test/bin/) use it, so they need no network and no token.

require "fileutils"
require "json"
require "open3"
require "tmpdir"

class FakeGitHub
  # An answer is the file named after the path, with "/" as "__" and the query left out. Like the real
  # gh, it applies --jq, and it fails with a message when nothing answers.
  GH = <<~'BASH'
    #!/usr/bin/env bash
    [ "$1" = api ] || { echo "fake gh: only 'gh api' is supported" >&2; exit 1; }
    shift
    method="" path="" jq="" fields=()
    while [ $# -gt 0 ]; do
      case "$1" in
        -X | --method) method=$2; shift 2 ;;
        --jq) jq=$2; shift 2 ;;
        -f | -F | --raw-field | --field) fields+=("$2"); shift 2 ;;
        --silent | --paginate) shift ;;
        *) path=$1; shift ;;
      esac
    done
    [ -n "$method" ] || { [ ${#fields[@]} -gt 0 ] && method=POST || method=GET; }
    name=${path%%\?*}; name=${name//\//__}
    if [ "$method" != GET ]; then
      printf '%s\0' "$method" "$path" "${fields[@]}" | jq -Rsc 'split("\u0000")[:-1]' >> "$FAKE_GITHUB/writes"
      name="$method $name"
      [ -f "$FAKE_GITHUB/$name" ] || exit 0
    fi
    [ -f "$FAKE_GITHUB/$name" ] || { echo "fake gh: HTTP 404 for $method $path" >&2; exit 1; }
    if [ -n "$jq" ]; then jq -r "$jq" "$FAKE_GITHUB/$name"; else cat "$FAKE_GITHUB/$name"; fi
  BASH

  attr_reader :dir

  def initialize
    @dir = Dir.mktmpdir("fake-github")
    FileUtils.mkdir_p(File.join(@dir, "bin"))
    File.write(File.join(@dir, "bin/gh"), GH)
    FileUtils.chmod(0o755, File.join(@dir, "bin/gh"))
  end

  def answer(path, data) = File.write(File.join(@dir, path.gsub("/", "__")), JSON.generate(data))

  # The calls that would change something: [method, path, field, field, ...].
  def writes
    file = File.join(@dir, "writes")
    File.exist?(file) ? File.readlines(file, encoding: "UTF-8").map { |line| JSON.parse(line) } : []
  end

  def env = {"PATH" => "#{@dir}/bin:#{ENV.fetch("PATH")}", "FAKE_GITHUB" => @dir}

  def remove = FileUtils.rm_rf(@dir)
end
