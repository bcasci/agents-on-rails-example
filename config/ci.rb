# config/ci.rb: a starter. Rails' bin/ci runs this file. Instead of its own list of steps, it reads
# the `ci` steps of the `checks` section of config/harness.yml, the list the git hooks also use, and
# gives each one to Rails as a step. bin/checks runs the step, so its output goes to tmp/checks/ and
# the screen stays short.
# Every step runs and the run fails at the end, as in Rails; a failed fail_fast step stops it.
#
#   bin/ci                  every group, in the order the list first names them
#   bin/ci --group NAME     only the steps of that group, so CI can run the groups side by side
#
# A step's group is its `group` key. A step without one is in the group "checks".
require "date"
require "yaml"

groups = YAML.load_file(File.expand_path("harness.yml", __dir__), permitted_classes: [Date]).fetch("checks")
  .select { |check| check.fetch("when").include?("ci") }
  .group_by { |check| check.fetch("group", "checks") }
checks = ARGV.empty? ? groups.values.flatten : (ARGV[0] == "--group" && groups[ARGV[1]])

CI.run do
  if checks
    checks.each do |check|
      step check.fetch("name"), "bin/checks", "ci", check.fetch("name")
      # This step's own result. success? would also count every step before it.
      break if check["fail_fast"] && !results.last
    end
  else
    failure "bin/ci: no group #{ARGV[1].inspect}",
      "Run bin/ci alone, or with --group NAME. The groups: #{groups.keys.join(", ")}."
    results << false
  end
end
