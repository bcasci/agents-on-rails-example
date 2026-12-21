require "test_helper"
require "open3"
require "rails/generators"
require "rails/generators/test_case"
require "tmpdir"

# The base class for the tests of this repo's generators. Each test writes into its own temporary
# folder, never into the app. The rules are looked up in this repo's real docs/standards/.
class GeneratorTestCase < Rails::Generators::TestCase
  setup { self.destination_root = Dir.mktmpdir("generators") }
  teardown { FileUtils.remove_entry(destination_root) }

  # A generator refuses the name of a class the app already has. These tests write elsewhere, so a real
  # Invoice model in the app must not stop them.
  def run_generator(arguments = [], config = {})
    super(arguments + ["--skip-collision-check"], config)
  end

  def written_files
    Dir.glob("**/*", File::FNM_DOTMATCH, base: destination_root)
      .select { |path| File.file?(File.join(destination_root, path)) }.sort
  end

  def content(path) = File.read(File.join(destination_root, path))

  # Runs the generator as the command line does, for a run that must fail.
  # Returns what it printed on standard error.
  def refused_generator(arguments)
    capture(:stderr) do
      exit_error = assert_raises(SystemExit) { run_generator(arguments) }
      assert_equal 1, exit_error.status
    end
  end
end
