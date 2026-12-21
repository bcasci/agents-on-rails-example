require "test_helper"
require "open3"

# Runs bin/check-limits in a throwaway repo with a main branch to compare with. There only app/ counts as
# code, so that the script does not count itself.
class CheckLimitsTest < ActiveSupport::TestCase
  def setup
    @dir = Dir.mktmpdir("limits")
    @origin = File.join(@dir, "origin")
    write "bin/check-limits", Rails.root.join("bin/check-limits").read.sub(/^CODE = .*/, 'CODE = "app/**/*.rb"')
    FileUtils.chmod(0o755, File.join(@origin, "bin/check-limits"))
    write "app/models/order.rb", "# A comment\n\nclass Order\nend\n"
    write "test/models/order_test.rb", "one\ntwo\nthree\n"
    limit 1.5
    git @origin, "init", "-q", "-b", "main"
    git @origin, "add", "."
    git @origin, "-c", "user.name=t", "-c", "user.email=t@example.com", "commit", "-q", "-m", "start"
    git @dir, "clone", "-q", @origin, "repo"
    @repo = File.join(@dir, "repo")
  end

  def teardown = FileUtils.rm_rf(@dir)

  test "a number within its limit passes" do
    output, status = check

    assert status.success?, output
    assert_includes output, "test_ratio: 1.5, limit 1.5"
  end

  test "a change that makes the number worse fails with the number the limit and what to do" do
    write "test/models/order_test.rb", "one\ntwo\nthree\nfour\n"
    output, status = check

    assert_equal 1, status.exitstatus
    assert_equal "Lines of test per line of code is 2.0, over its limit of 1.5 (limits.test_ratio in config/harness.yml). " \
                 "Bring the number down; do not change the limit.\n", output
  end

  test "a change that loosens the limit fails" do
    limit 3.0
    output, status = check

    assert_equal 1, status.exitstatus
    assert_includes output, "raises the limit of lines of test per line of code from 1.5 to 3.0"
    assert_includes output, "Only the owner may loosen a limit"
  end

  # Turning the direction around must not turn a looser limit into a tighter one.
  test "a change of direction does not loosen the limit" do
    write "config/harness.yml", {"limits" => {"test_ratio" => {"value" => 3.0, "better" => "higher"}}}.to_yaml

    assert_includes check.first, "raises the limit"
  end

  test "a change that removes the limit fails" do
    write "config/harness.yml", "limits: {}\n"
    output, status = check

    assert_equal 1, status.exitstatus
    assert_includes output, "removes the limit of lines of test per line of code, 1.5"
  end

  test "a better number passes and suggests a tighter limit" do
    write "test/models/order_test.rb", "one\n"
    output, status = check

    assert status.success?, output
    assert_includes output, "you may propose 0.5 as the new limit"
  end

  test "a new limit passes and a limit measured elsewhere is not an error" do
    write "config/harness.yml", {"limits" => {"test_ratio" => {"value" => 1.5, "better" => "lower"},
                                              "slow_test_seconds" => {"value" => 1, "better" => "lower"}}}.to_yaml
    output, status = check

    assert status.success?, output
    assert_includes output, "slow_test_seconds: not measured here, limit 1"
  end

  test "a change that adds a recorded problem fails" do
    write ".standard_todo.yml", {"ignore" => [{"app/models/order.rb" => ["Style/Example"]}]}.to_yaml
    output, status = check

    assert_equal 1, status.exitstatus
    assert_includes output, "The change adds app/models/order.rb: Style/Example to the recorded existing problems."
  end

  private

  # Files go to the main branch until it is cloned, and to the clone, the change being checked, after that.
  def write(path, text)
    file = File.join(@repo || @origin, path)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, text)
  end

  def limit(value) = write("config/harness.yml", {"limits" => {"test_ratio" => {"value" => value, "better" => "lower"}}}.to_yaml)

  def check = Open3.capture2e(File.join(@repo, "bin/check-limits"))

  def git(dir, *args) = system("git", *args, chdir: dir, exception: true)
end
