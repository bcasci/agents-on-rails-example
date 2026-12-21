require_relative "generator_test_case"
require_relative "../../../../lib/generators/custom/model/model_generator"

class ModelGeneratorTest < GeneratorTestCase
  tests Custom::Generators::ModelGenerator

  CHECK = File.expand_path("../../../../bin/check-generator-todos", __dir__)

  # The test file generator is part of every run, so its rules count too.
  class WithABrokenRule < Custom::Generators::ModelGenerator
    rule "docs/standards/models.md#no-such-rule"
  end

  test "makes the model, its test and its migration" do
    run_generator %w[Invoice customer:references total_cents:integer]

    migration = written_files.grep(%r{\Adb/migrate/\d+_create_invoices\.rb\z}).sole
    assert_equal ["app/models/invoice.rb", migration, "test/models/invoice_test.rb"], written_files
    assert_includes content(migration), "t.references :customer, null: false, foreign_key: true"
    assert_includes content(migration), "t.integer :total_cents"
    assert_includes content(migration), "t.timestamps"
  end

  test "the model shows each rule, and the association that the command named" do
    run_generator %w[Invoice customer:references]
    model = content("app/models/invoice.rb")

    %w[associations validations scopes callbacks].each do |id|
      assert_includes model, "# Rule: docs/standards/models.md##{id}\n"
    end
    assert_includes model, "\n  belongs_to :customer\n"
  end

  test "--plain makes a class with no table and its test, and no migration" do
    run_generator %w[InvoiceTotal --plain]

    assert_equal ["app/models/invoice_total.rb", "test/models/invoice_total_test.rb"], written_files
    assert_includes content("app/models/invoice_total.rb"), "\nclass InvoiceTotal\n"
  end

  test "a broken rule leaves no file behind" do
    assert_raises(Custom::Generators::RuleCitation::NotFound) do
      WithABrokenRule.new(["Invoice"], {}, destination_root: destination_root)
    end
    assert_empty written_files
  end

  test "a model that exists is left alone, and nothing else is written" do
    run_generator ["Invoice"]
    File.write(File.join(destination_root, "app/models/invoice.rb"), "mine")
    before = written_files

    assert_includes refused_generator(["Invoice"]), "app/models/invoice.rb already exists"
    assert_equal "mine", content("app/models/invoice.rb")
    assert_equal before, written_files
  end

  test "the leftover-mark check names the file and line of each mark, and passes once they are gone" do
    run_generator ["Invoice"]
    system("git", "init", "--quiet", destination_root, exception: true)
    marks = written_files.reject { |path| path.start_with?(".git/") }.flat_map do |path|
      content(path).lines.each.with_index(1).filter_map { |line, number| "#{path}:#{number}" if line.include?("# TODO(generator)") }
    end

    output, status = Open3.capture2(CHECK, chdir: destination_root)
    assert_equal 1, status.exitstatus
    assert_equal marks.sort, output.lines.map { |line| line[/\A[^:]+:\d+/] }.sort
    assert_equal 7, marks.size

    marks.map { |mark| mark.split(":").first }.uniq.each do |path|
      File.write(File.join(destination_root, path), content(path).lines.grep_v(/# TODO\(generator\)/).join)
    end
    output, status = Open3.capture2(CHECK, chdir: destination_root)
    assert_equal ["", 0], [output, status.exitstatus]
  end

  test "the leftover-mark check reads only the files it is given, and passes an ordinary TODO comment" do
    run_generator ["Invoice"]
    File.write(File.join(destination_root, "ordinary.rb"), "# TODO: tidy this\n")

    _output, clean = Open3.capture2(CHECK, "ordinary.rb", chdir: destination_root)
    output, marked = Open3.capture2(CHECK, "ordinary.rb", "app/models/invoice.rb", chdir: destination_root)

    assert_equal [0, 1], [clean.exitstatus, marked.exitstatus]
    assert_equal ["app/models/invoice.rb"], output.lines.map { |line| line.split(":").first }.uniq
  end
end
