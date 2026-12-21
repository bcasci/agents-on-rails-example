require "test_helper"
require "open3"

class CountChecklistTest < ActiveSupport::TestCase
  SCRIPT = Rails.root.join(".github/review/count-checklist").to_s
  TEMPLATE = Rails.root.join(".github/pull_request_template.md")

  test "passes when every line is ticked" do
    output, passed = count("- [x] Sorts by name\n* [X] Shows the date")

    assert passed, output
    assert_equal "All 2 lines ticked.", output
  end

  test "fails and names the first line that is not ticked" do
    output, passed = count("- [x] Sorts by name\n- [ ] Shows the date")

    assert_not passed
    assert_includes output, "1 line(s) not ticked, first: - [ ] Shows the date"
  end

  test "fails when the checklist has no line" do
    output, passed = count("Nothing yet.")

    assert_not passed
    assert_includes output, "No line of the acceptance checklist is ticked."
  end

  test "fails when the description has no checklist" do
    output, passed = run_script("- [x] A ticked line outside the markers")

    assert_not passed
    assert_includes output, "no acceptance checklist"
  end

  test "the pull request template holds a checklist that nobody has ticked yet" do
    _, passed = run_script(TEMPLATE.read)
    assert_not passed

    output, passed = run_script(TEMPLATE.read.sub("- [ ]", "- [x]"))
    assert passed, output
  end

  private

  def count(lines) = run_script("<!-- checklist:start -->\n#{lines}\n<!-- checklist:end -->")

  def run_script(description)
    output, status = Open3.capture2e(SCRIPT, "-", stdin_data: description)
    [output.strip, status.success?]
  end
end
