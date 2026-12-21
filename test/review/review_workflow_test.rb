require "test_helper"
require_relative "../support/fake_github"

# Runs the `run` steps of .github/workflows/review.yml, in order, with bash and a stand-in for GitHub, and
# reads the status the last step posts. The triggers and the checkout are GitHub's own, and are not tested.
class ReviewWorkflowTest < ActiveSupport::TestCase
  WORKFLOW = Rails.root.join(".github/workflows/review.yml").read
  SHA = "a" * 40

  def setup
    @github = FakeGitHub.new
    @workspace = Dir.mktmpdir("workspace")
    @temp = Dir.mktmpdir("runner-temp")
    rules = File.join(@workspace, "rules/.github/review")
    FileUtils.mkdir_p(rules)
    FileUtils.cp(Rails.root.join(".github/review/count-checklist"), rules)
  end

  def teardown
    @github.remove
    FileUtils.rm_rf([@workspace, @temp])
  end

  test "a finished checklist passes and the status says no agent reviewed the code" do
    state, description = review(checklist("- [x] The page lists orders — test/a_test.rb", "- [x] It sorts — test/b_test.rb"))

    assert_equal "success", state
    assert_equal "Checklist only: All 2 lines ticked. No agent reviewed the code.", description
  end

  test "an unticked line fails and the status names it" do
    state, description = review(checklist("- [x] The page lists orders", "- [ ] It sorts"))

    assert_equal "failure", state
    assert_includes description, "1 line(s) not ticked, first: - [ ] It sorts"
  end

  test "a description with no checklist fails" do
    ["Fixes a bug.", nil, "- [x] a tick outside the markers"].each do |body|
      state, description = review(body)

      assert_equal "failure", state, body.inspect
      assert_includes description, "no acceptance checklist"
    end
  end

  test "a long reason is cut to the length github accepts" do
    _, description = review(checklist("- [ ] #{"long " * 60}"))

    assert_equal 140, description.length
  end

  test "a dependabot pull request passes without a checklist and says so" do
    state, description = review("Bumps rails.", author: "dependabot[bot]", commits: ["dependabot[bot]"])

    assert_equal "success", state
    assert_equal "Dependabot update: no checklist to count. No agent reviewed the code.", description
  end

  test "a dependabot pull request needs a checklist once someone else adds a commit" do
    ["octocat", nil].each do |other|
      state, = review("Bumps rails.", author: "dependabot[bot]", commits: ["dependabot[bot]", other])

      assert_equal "failure", state
    end
  end

  test "a step that breaks posts an error never a pass" do
    state, description = review(checklist("- [x] Done"), job_status: "failure")

    assert_equal "error", state
    assert_includes description, "did not finish"
  end

  test "the agent step is off and is a valid workflow when turned on" do
    assert_not_includes steps(WORKFLOW).pluck("name"), "Review with a second agent"

    agent = steps(turned_on).find { |step| step["name"] == "Review with a second agent" }
    assert_includes agent["env"].keys, "ANTHROPIC_API_KEY"
    _, error, status = Open3.capture3("bash", "-n", stdin_data: agent["run"])
    assert status.success?, error
  end

  # A stand-in for the coding tool prints the findings, so this proves how the workflow reads a verdict.
  test "once on the agents verdict decides the status" do
    {"No blocking problems.\n\nVERDICT: pass\n" => "success", "- a bug\nVERDICT: fail" => "failure",
     "I think it is fine." => "error", "" => "error"}.each do |findings, expected|
      state, description = review(checklist("- [x] Done"), workflow: turned_on, findings: findings)

      assert_equal expected, state, findings.inspect
      assert_not_includes description, "No agent"
    end
  end

  private

  def checklist(*lines) = ["Text.", "<!-- checklist:start -->", *lines, "<!-- checklist:end -->"].join("\n")

  def steps(text) = YAML.safe_load(text).fetch("jobs").fetch("review").fetch("steps")

  # What a person does to turn the agent on: remove the first "# " between the two marker lines.
  def turned_on
    WORKFLOW.sub(/^ *# agent: start\n(.*?)^ *# agent: end\n/m) { $1.gsub(/^(\s*)# ?/, '\1') }
  end

  # Runs the steps for one pull request and returns the state and description of the status it posts last.
  def review(body, author: "octocat", commits: [author], job_status: "success", workflow: WORKFLOW, findings: nil)
    FileUtils.rm_rf(Dir.glob(File.join(@temp, "*")))
    pulls = "repos/me/app/pulls/7"
    @github.answer(pulls, {body: body})
    @github.answer("#{pulls}/commits", commits.map { |login| {author: login && {login: login}} })
    agent(findings) if findings

    env = @github.env.merge("REPO" => "me/app", "NUMBER" => "7", "AUTHOR" => author, "SHA" => "HEAD", "BASE_SHA" => "HEAD",
      "STATUS_PATH" => "repos/me/app/statuses/#{SHA}", "RUN_URL" => "https://example.com/run",
      "RUNNER_TEMP" => @temp, "GITHUB_WORKSPACE" => @workspace, "GITHUB_OUTPUT" => File.join(@temp, "output"),
      "JOB_STATUS" => job_status, "LC_ALL" => "C.UTF-8")
    steps(workflow).each do |step|
      next unless step["run"]
      next if step["if"].to_s.include?("outputs.review") && !File.exist?(File.join(@temp, "output"))

      # GitHub runs each `run` step with `bash -e`.
      output, status = Open3.capture2e(env, "bash", "-e", "-c", step["run"], chdir: @workspace)
      assert status.success?, "#{step["name"]}: #{output}"
    end

    method, path, *fields = @github.writes.last
    assert_equal ["POST", "repos/me/app/statuses/#{SHA}"], [method, path]
    fields = fields.to_h { |field| field.split("=", 2) }
    assert_equal "review", fields["context"]
    fields.values_at("state", "description")
  end

  # Stand-ins for npm and claude, and a pull request checkout with one commit to diff.
  def agent(findings)
    {"npm" => "exit 0", "claude" => "cat \"$FAKE_GITHUB/findings\""}.each do |name, body|
      path = File.join(@github.dir, "bin", name)
      File.write(path, "#!/usr/bin/env bash\n#{body}\n")
      FileUtils.chmod(0o755, path)
    end
    File.write(File.join(@github.dir, "findings"), findings)
    File.write(File.join(@workspace, "rules/REVIEW.md"), "rules")
    File.write(File.join(@workspace, "rules/.github/review/prompt.md"), "prompt")
    head = File.join(@workspace, "head")
    return if File.directory?(head)

    FileUtils.mkdir_p(head)
    system("git -C #{head} init -q && git -C #{head} -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m one", exception: true)
  end
end
