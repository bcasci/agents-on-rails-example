require "test_helper"
require_relative "../support/fake_github"

# Each test builds a throwaway repo whose bin/rails prints the times of a few tests, answers for GitHub from a
# stand-in, and runs bin/weekly-cleanup.
class WeeklyCleanupTest < ActiveSupport::TestCase
  WORKFLOW = Rails.root.join(".github/workflows/weekly-cleanup.yml").read
  ISSUES = "repos/me/app/issues"
  SLOW = "OrderTest#test_a_slow_one"

  def setup
    @github = FakeGitHub.new
    @repo = Dir.mktmpdir("weekly")
    %w[bin config].each { |folder| FileUtils.mkdir_p(File.join(@repo, folder)) }
    FileUtils.cp(Rails.root.join("bin/weekly-cleanup"), File.join(@repo, "bin/weekly-cleanup"))
    tests({"OrderTest#test_a_fast_one" => 0.01, SLOW => 2.5})
    harness
    open_issues
  end

  def teardown
    @github.remove
    FileUtils.rm_rf(@repo)
  end

  # --- What counts as a finding ---

  test "a test slower than the limit is a finding and the job does not fail" do
    output, status = run_script

    assert status.success?, output
    assert_equal [{"check" => "slow-test", "subject" => SLOW, "detail" => "took 2.5 seconds; the limit is 1.0"}], findings
    assert_empty @github.writes, "without --issue nothing is written to GitHub"
  end

  test "the limit comes from the harness file" do
    harness "limits" => {"slow_test_seconds" => {"value" => 2.5, "better" => "lower"}}
    run_script

    assert_empty findings
  end

  test "an exception hides its finding through its end date" do
    [Date.current, Date.current + 30].each do |date|
      harness "exceptions" => [exception(date)]
      run_script

      assert_empty findings
    end
  end

  test "an exception past its end date is a finding and hides nothing" do
    harness "exceptions" => [exception(Date.current - 1)]
    run_script

    assert_equal ["slow-test", "expired-exception"], findings.pluck("check")
    assert_includes findings.last["detail"], "ended on #{Date.current - 1}"
  end

  test "an exception for another test or check hides nothing" do
    harness "exceptions" => [exception(Date.current + 1).merge("subject" => "OtherTest#test_x"),
      exception(Date.current + 1).merge("check" => "long-file")]
    run_script

    assert_equal [SLOW], findings.pluck("subject")
  end

  test "an exception without an end date is a finding" do
    harness "exceptions" => [exception(nil)]
    run_script

    assert_includes findings.last["detail"], "has no end date"
  end

  test "a failing test does not fail the job" do
    tests({SLOW => 2.5}, exit_code: 1)
    output, status = run_script

    assert status.success?, output
    assert_equal 1, findings.size
  end

  test "it fails and says why when it could not measure" do
    tests({})
    output, status = run_script

    assert_equal 1, status.exitstatus
    assert_includes output, "timed no test, so nothing was measured"
  end

  # --- One issue ---

  test "the first run with findings opens one issue" do
    @github.answer("POST #{ISSUES}", {number: 5})
    output, status = run_script("--issue")

    assert status.success?, output
    assert_includes output, "Opened issue #5."
    assert_equal 1, @github.writes.size
    method, path, title, body = @github.writes.first
    assert_equal ["POST", ISSUES, "title=Weekly cleanup"], [method, path, title]
    assert_includes body, "**slow-test** `#{SLOW}`: took 2.5 seconds"
  end

  test "the next run updates the same issue" do
    open_issues issue(5)
    output, = run_script("--issue")

    assert_includes output, "Updated issue #5."
    assert_equal [["PATCH", "#{ISSUES}/5"]], @github.writes.map { |write| write.first(2) }
  end

  test "a clean run closes the issue" do
    tests({"OrderTest#test_a_fast_one" => 0.01})
    open_issues issue(5)
    output, = run_script("--issue")

    assert_includes output, "closed issue #5"
    assert_equal ["PATCH", "#{ISSUES}/5", "state=closed"], @github.writes.last
  end

  test "a clean run with no open issue writes nothing" do
    tests({"OrderTest#test_a_fast_one" => 0.01})
    run_script("--issue")

    assert_empty @github.writes
  end

  test "it never touches an issue someone else wrote" do
    @github.answer("POST #{ISSUES}", {number: 9})
    open_issues issue(5, login: "octocat"), issue(6, body: "a report"), issue(7, body: nil)
    output, = run_script("--issue")

    assert_includes output, "Opened issue #9."
  end

  test "the issue lists the exceptions that still hold" do
    tests({SLOW => 2.5, "OrderTest#test_another" => 3.0})
    harness "exceptions" => [exception(Date.current + 9)]
    run_script("--issue")

    assert_includes @github.writes.first.last, "`#{SLOW}`, until #{Date.current + 9}: It waits for a real clock."
  end

  # --- The workflow ---

  test "the workflow is told whether there are findings" do
    run_script
    assert_equal "tripped=true\n", File.read(File.join(@repo, "output"))
  end

  test "the agent step is off and is a valid workflow when turned on" do
    assert_not_includes names(WORKFLOW), "Let an agent fix one finding"

    turned_on = WORKFLOW.sub(/^ *# agent: start\n(.*?)^ *# agent: end\n/m) { $1.gsub(/^(\s*)# ?/, '\1') }
    assert_equal ["Measure", "Let an agent fix one finding", "Open the pull request"], names(turned_on).last(3)
    steps(turned_on).last(2).each do |step|
      _, error, status = Open3.capture3("bash", "-n", stdin_data: step["run"])
      assert status.success?, error
    end
  end

  test "the second measurement works when turned on" do
    path = File.join(@repo, "bin/weekly-cleanup")
    script = File.read(path, encoding: "UTF-8")
    on = script.sub("      *slow_tests\n", "").sub("# *long_files", "*long_files")
      .sub(/^  # def long_files\n.*?^  # end\n/m) { |method| method.gsub(/^  # /, "  ") }
    File.write(path, on)
    harness "limits" => {"file_lines" => {"value" => 2, "better" => "lower"}}
    FileUtils.mkdir_p(File.join(@repo, "app/models"))
    File.write(File.join(@repo, "app/models/order.rb"), "class Order\n  # a comment\nend\n")
    output, status = run_script

    assert status.success?, output
    assert_equal [{"check" => "long-file", "subject" => "app/models/order.rb", "detail" => "has 3 lines; the limit is 2"}], findings
  end

  private

  def steps(text) = YAML.safe_load(text).fetch("jobs").fetch("cleanup").fetch("steps")

  def names(text) = steps(text).pluck("name")

  def tests(times, exit_code: 0)
    path = File.join(@repo, "bin/rails")
    lines = times.map { |name, seconds| "#{name} = #{format("%.2f", seconds)} s = ." }
    File.write(path, "#!/usr/bin/env bash\ncat <<'OUT'\n#{lines.join("\n")}\nOUT\nexit #{exit_code}\n")
    FileUtils.chmod(0o755, path)
  end

  def harness(sections = {}) = File.write(File.join(@repo, "config/harness.yml"), {"limits" => {}, "exceptions" => []}.merge(sections).to_yaml)

  def exception(date) = {"check" => "slow-test", "subject" => SLOW, "reason" => "It waits for a real clock.", "until" => date}

  def open_issues(*list) = @github.answer(ISSUES, list)

  def issue(number, login: "github-actions[bot]", body: "<!-- weekly-cleanup -->\nOld findings") = {number: number, user: {login: login}, body: body}

  def findings = JSON.parse(File.read(File.join(@repo, "tmp/weekly-cleanup/findings.json")))

  def run_script(*args)
    env = @github.env.merge("GITHUB_REPOSITORY" => "me/app", "GITHUB_OUTPUT" => File.join(@repo, "output"))
    Open3.capture2e(env, File.join(@repo, "bin/weekly-cleanup"), *args)
  end
end
