require_relative "../../custom_cop_test_case"

class NoDataChangeInMigrationTest < CustomCopTestCase
  RULE = RuboCop::Cop::Custom::NoDataChangeInMigration
  MIGRATION = "db/migrate/20270101000000_add_status_to_customers.rb"

  def test_refuses_each_method_that_writes_or_loops_over_rows
    RULE::DATA_METHODS.each do |method|
      assert_refused RULE, MIGRATION, "Customer.#{method}", "docs/standards/migrations.md"
    end
  end

  def test_refuses_sql_that_changes_data
    [
      %(execute "UPDATE customers SET status = 'active'"),
      %(execute "  delete from sessions"),
      %(connection.exec_insert("INSERT INTO plans (name) VALUES ('Free')")),
      %(execute "UPDATE customers SET status = '\#{status}'"),
      "execute <<~SQL.squish\n  UPDATE customers\n  SET status = 'active'\nSQL"
    ].each { |code| assert_refused RULE, MIGRATION, code, "one-time rake task" }
  end

  def test_accepts_schema_changes
    [
      "add_column :customers, :status, :string",
      %(execute "CREATE INDEX index_customers_on_status ON customers (status)"),
      %(execute "CREATE TRIGGER t AFTER UPDATE ON customers BEGIN SELECT 1; END"),
      "execute(sql)",
      "execute"
    ].each { |code| assert_accepted RULE, MIGRATION, code }
  end

  def test_applies_to_every_migration_folder_and_nothing_else
    code = "Customer.update_all(status: 1)"

    assert_refused RULE, "db/queue_migrate/20270101000000_probe.rb", code, "lib/tasks/"
    assert_accepted RULE, "lib/tasks/data.rake", code
    assert_accepted RULE, "db/migrate/20270101000000_add_service_name.active_storage.rb", code
  end
end
