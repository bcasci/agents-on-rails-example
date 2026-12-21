require "test_helper"

# Runs bin/checks with this repo's own list, in a throwaway copy with one changed file.
class ChecksTest < ActiveSupport::TestCase
  test "the commit step for Ruby gets a changed agent hook, although its folder is hidden" do
    Dir.mktmpdir("checks") do |repo|
      %w[bin/checks config/harness.yml].each do |path|
        FileUtils.mkdir_p File.join(repo, File.dirname(path))
        FileUtils.cp Rails.root.join(path), File.join(repo, path)
      end
      File.write File.join(repo, "bin/standardrb"), "#!/bin/sh\necho \"checked $*\"\nexit 1\n", perm: 0o755
      system "git", "init", "-q", chdir: repo, exception: true
      FileUtils.mkdir_p File.join(repo, ".claude/hooks")
      File.write File.join(repo, ".claude/hooks/pre-bash-guard.rb"), "x = 1\n"
      system "git", "add", ".", chdir: repo, exception: true

      output, = Open3.capture2e("bin/checks", "commit", chdir: repo)

      assert_match(/^FAIL\s+standardrb/, output)
      assert_includes File.read(File.join(repo, "tmp/checks/standardrb.log")), ".claude/hooks/pre-bash-guard.rb"
    end
  end
end
