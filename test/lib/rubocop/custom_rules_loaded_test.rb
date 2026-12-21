require "test_helper"
require "open3"

# The other tests in this folder run each rule directly. This one runs bin/standardrb, the command of
# the standardrb step, and proves that it loads the custom rules through .standard.yml.
class CustomRulesLoadedTest < ActiveSupport::TestCase
  test "bin/standardrb runs the custom rules" do
    output, status = Open3.capture2e("bin/standardrb", "--stdin", "app/models/customer.rb",
      stdin_data: "customer.save(validate: false)\n", chdir: Rails.root.to_s)

    assert_equal 1, status.exitstatus, output
    assert_includes output, "Custom/NoValidateFalse"
  end
end
