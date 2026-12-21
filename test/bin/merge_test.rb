require "test_helper"
require_relative "../support/fake_github"

# Each test builds a throwaway repo with a main branch, answers for GitHub from a stand-in, and runs bin/merge.
class MergeTest < ActiveSupport::TestCase
  SHA = "a" * 40
  PULL = "repos/me/app/pulls/7"

  def setup
    @github = FakeGitHub.new
    @dir = Dir.mktmpdir("merge")
    @repo = File.join(@dir, "repo")
    %w[bin/merge .github/review/count-checklist].each do |file|
      FileUtils.mkdir_p(File.dirname(File.join(@repo, file)))
      FileUtils.cp(Rails.root.join(file), File.join(@repo, file))
    end
    harness "**/AGENTS.md", "REVIEW.md", "config/harness.yml", ".githooks/**/*"
    git "init", "-q", "-b", "main"
    git "add", "."
    git "-c", "user.name=t", "-c", "user.email=t@example.com", "commit", "-q", "-m", "start"
    git "remote", "add", "origin", @repo
    pull_request
  end

  def teardown
    @github.remove
    FileUtils.rm_rf(@dir)
  end

  test "it merges that exact commit when every rule holds" do
    output, status = merge

    assert status.success?, output
    assert_includes output, "merged-sha"
    assert_equal [["PUT", "#{PULL}/merge", "merge_method=squash", "sha=#{SHA}"]], @github.writes
  end

  test "it refuses and names a status that is not a pass" do
    %w[ci review].each do |name|
      %w[failure error pending missing].each do |state|
        statuses({"ci" => "success", "review" => "success"}.merge(name => state))

        assert_refused "status #{name} is #{state} on aaaaaaaa"
      end
    end
  end

  test "it names every status that is not a pass" do
    statuses("ci" => "failure", "review" => "pending")

    assert_refused "status ci is failure on aaaaaaaa. status review is pending on aaaaaaaa."
  end

  test "it refuses a change to an owner file and names the file" do
    ["config/harness.yml", "AGENTS.md", "app/models/AGENTS.md", ".githooks/pre-commit"].each do |file|
      files({filename: "app/models/order.rb"}, {filename: file})

      assert_refused "changes rule files (#{file})"
    end
  end

  test "it refuses a renamed owner file" do
    files({filename: "docs/old.md", previous_filename: "REVIEW.md"})

    assert_refused "changes rule files (REVIEW.md)"
  end

  # The list is read from the main branch, so a branch cannot take a file off it.
  test "a shorter list in the branch changes nothing" do
    harness
    files({filename: "REVIEW.md"})

    assert_refused "changes rule files (REVIEW.md)"
  end

  test "it refuses the owner label" do
    pull_request(labels: [{name: "owner-merges"}])

    assert_refused "has the label owner-merges"
  end

  test "it refuses when github leaves out a changed file" do
    pull_request(changed_files: 2)

    assert_refused "did not list every changed file"
  end

  test "it refuses an unfinished checklist" do
    pull_request(body: "<!-- checklist:start -->\n- [ ] Sorts\n<!-- checklist:end -->")

    assert_refused "the acceptance checklist is not finished: 1 line(s) not ticked"
  end

  test "a dependabot pull request needs no checklist but needs its statuses" do
    pull_request(body: "Bumps rails.", user: {login: "dependabot[bot]"})
    statuses("ci" => "success")
    assert_refused "status review is missing"

    statuses("ci" => "success", "review" => "success")
    output, status = merge
    assert status.success?, output
  end

  test "it refuses a branch behind its base" do
    @github.answer("repos/me/app/compare/main...#{SHA}", {behind_by: 3})

    assert_refused "3 commits behind main"
  end

  test "it refuses a commit that is not the latest" do
    pull_request(head: {sha: "b" * 40})

    assert_refused "aaaaaaaa is not the latest commit of pull request 7; bbbbbbbb is"
  end

  test "it refuses a closed pull request" do
    pull_request(state: "closed")

    assert_refused "pull request 7 is not open"
  end

  test "it says how to call it" do
    output, status = run_merge("7", "abc")

    assert_equal 2, status.exitstatus
    assert_includes output, "usage: bin/merge"
  end

  private

  def harness(*owner_files)
    FileUtils.mkdir_p(File.join(@repo, "config"))
    File.write(File.join(@repo, "config/harness.yml"), {"owner_files" => owner_files}.to_yaml)
  end

  # A pull request that may merge. Each test changes the one thing it is about.
  def pull_request(**changes)
    @github.answer(PULL, {state: "open", head: {sha: SHA}, base: {ref: "main"}, labels: [], changed_files: 1,
                          user: {login: "octocat"},
                          body: "<!-- checklist:start -->\n- [x] Sorts\n<!-- checklist:end -->"}.merge(changes))
    files({filename: "app/models/order.rb"}) unless changes.any?
    statuses("ci" => "success", "review" => "success") unless changes.any?
    @github.answer("repos/me/app/compare/main...#{SHA}", {behind_by: 0})
    @github.answer("PUT #{PULL}/merge", {sha: "merged-sha"})
  end

  def files(*list) = @github.answer("#{PULL}/files", list)

  def statuses(states)
    present = states.reject { |_, state| state == "missing" }
    @github.answer("repos/me/app/commits/#{SHA}/status", {statuses: present.map { |name, state| {context: name, state: state} }})
  end

  def merge = run_merge("7", SHA)

  def run_merge(*args) = Open3.capture2e(@github.env.merge("REPO" => "me/app"), "bin/merge", *args, chdir: @repo)

  def assert_refused(reason)
    output, status = merge

    assert_equal 1, status.exitstatus, output
    assert_includes output, "merge refused: "
    assert_includes output, reason
    assert_empty @github.writes, "a refused pull request must not merge"
  end

  def git(*args) = system("git", *args, chdir: @repo, exception: true)
end
