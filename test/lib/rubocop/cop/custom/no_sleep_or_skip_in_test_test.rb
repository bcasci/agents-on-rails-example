require_relative "../../custom_cop_test_case"

class NoSleepOrSkipInTestTest < CustomCopTestCase
  RULE = RuboCop::Cop::Custom::NoSleepOrSkipInTest
  TEST_FILE = "test/system/customers_test.rb"

  def test_refuses_sleep_and_says_how_to_wait
    ["sleep 1", "sleep", "Kernel.sleep(0.5)"].each do |code|
      assert_refused RULE, TEST_FILE, code, "assert_text \"Saved\", wait: 5"
    end
  end

  def test_refuses_skip_and_says_to_fix_the_test
    ["skip", %(skip "fails sometimes")].each do |code|
      assert_refused RULE, TEST_FILE, code, "Fix the test"
    end
  end

  def test_accepts_a_wait_and_another_objects_skip
    ["assert_text \"Saved\", wait: 5", "importer.skip(row)"].each do |code|
      assert_accepted RULE, TEST_FILE, code
    end
  end

  def test_applies_to_tests_only
    assert_accepted RULE, "app/jobs/sync_job.rb", "sleep 1"
  end
end
