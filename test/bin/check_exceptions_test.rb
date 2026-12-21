require "test_helper"

# Runs bin/check-exceptions in a throwaway repo that has this repo's custom linter rules.
class CheckExceptionsTest < ActiveSupport::TestCase
  RULE = "Custom/NoValidateFalse"
  MODEL = "app/models/customer.rb"
  VIEW = "app/views/customers/show.html.erb"
  TODAY = Time.now.utc.to_date # the script reads the date in UTC

  def setup
    @repo = Dir.mktmpdir("check-exceptions")
    copy "bin/check-exceptions"
    Rails.root.glob("lib/rubocop/cop/custom/*.rb").each { |rule| copy rule.relative_path_from(Rails.root) }
    system("git", "init", "-q", @repo, exception: true)
    exceptions
  end

  def teardown = FileUtils.rm_rf(@repo)

  # --- This repo's own exception ---

  test "the skip in the Herb test needs its entry, and the entry ends" do
    copy "test/herb/custom_herb_rules_test.rb"
    assert_fails "custom_herb_rules_test.rb:", "turns off Custom/NoSleepOrSkipInTest with no approved exception"

    real = YAML.load_file(Rails.root.join("config/harness.yml"), permitted_classes: [Date]).fetch("exceptions")
      .find { |entry| entry["subject"] == "test/herb/custom_herb_rules_test.rb" }
    exceptions real.merge("until" => TODAY)
    assert_passes

    exceptions real.merge("until" => TODAY - 1)
    assert_fails "the exception for Custom/NoSleepOrSkipInTest in test/herb/custom_herb_rules_test.rb ended on #{TODAY - 1}"
  end

  # --- The entry ---

  test "an entry needs a check, a subject and a reason" do
    %w[check subject reason].each do |key|
      exceptions entry(key => " ")
      assert_fails "needs #{key}."
    end
  end

  test "an entry needs an end date at most 90 days ahead" do
    exceptions entry("until" => nil)
    assert_fails "needs an end date"

    exceptions entry("until" => TODAY + 90)
    assert_passes

    exceptions entry("until" => TODAY + 91)
    assert_fails "more than 90 days ahead"
  end

  test "an entry covers only its own file and rule" do
    write MODEL, "customer.save(validate: false) # standard:disable #{RULE}\n"
    exceptions entry("subject" => "app/models/order.rb"), entry("check" => "Custom/NoSleepOrSkipInTest")

    assert_fails "#{MODEL}:1: this comment turns off #{RULE}"
  end

  # --- The comment ---

  test "it reads each form of the comment that turns a rule off" do
    ["# rubocop:disable Style/For, #{RULE}", "# rubocop:todo #{RULE} -- later", "# standard:disable #{RULE}",
      "# rubocop:disable-next #{RULE}", "# rubocop:next -#{RULE}", "# rubocop:disable NoValidateFalse"].each do |comment|
      write MODEL, "#{comment}\n"
      assert_fails "#{MODEL}:1: this comment turns off #{RULE}"
    end
  end

  test "it reads the comment that turns an ERB rule off" do
    write VIEW, "<h1>Customers</h1> <%# herb:disable custom-no-literal-text %>\n"
    assert_fails "#{VIEW}:1: this comment turns off custom-no-literal-text"

    exceptions entry("check" => "custom-no-literal-text", "subject" => VIEW)
    assert_passes
  end

  test "no exception covers a comment that turns off every rule" do
    {MODEL => "# rubocop:disable all", VIEW => "<%# herb:linter ignore %>"}.each do |path, comment|
      write path, "#{comment}\n"
      exceptions entry("check" => "all", "subject" => path)
      assert_fails "#{path}:1: this comment turns off every custom linter rule"
      write path, ""
    end
  end

  test "it accepts another rule turned off, and the same words in a string" do
    write MODEL, "x = 1 # rubocop:disable Style/For\nTEXT = '# rubocop:disable #{RULE}'\n"
    assert_passes
  end

  test "it leaves out the code of gems, which CI installs in vendor" do
    write "vendor/bundle/gems/some_gem.rb", "# rubocop:disable all\n"
    assert_passes
  end

  private

  def entry(changes = {})
    {"check" => RULE, "subject" => MODEL, "reason" => "An old import.", "until" => TODAY + 30}.merge(changes)
  end

  def exceptions(*entries) = write("config/harness.yml", {"exceptions" => entries}.to_yaml)

  def copy(path)
    write path, Rails.root.join(path).read
    File.chmod(0o755, File.join(@repo, path)) if path.to_s.start_with?("bin/")
  end

  def write(path, text)
    full = File.join(@repo, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.write(full, text)
  end

  def run_check = Open3.capture2e("bin/check-exceptions", chdir: @repo)

  def assert_passes
    output, status = run_check
    assert status.success?, output
  end

  def assert_fails(*messages)
    output, status = run_check
    assert_equal 1, status.exitstatus, output
    messages.each { |message| assert_includes output, message }
  end
end
