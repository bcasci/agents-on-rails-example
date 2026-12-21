module RuboCop
  module Cop
    module Custom
      # Refuses a data change in a migration: a call that writes rows or loops over them, and a SQL string
      # that starts with UPDATE, INSERT or DELETE.
      #
      #   # bad
      #   Customer.where(status: nil).update_all(status: "active")
      #   execute "UPDATE customers SET status = 'active'"
      #
      #   # good
      #   add_column :customers, :status, :string
      #   execute "CREATE INDEX index_customers_on_status ON customers (status)"
      #
      # It reads names and text only. It does not see SQL held in a variable, or a write inside a method
      # that the migration calls.
      class NoDataChangeInMigration < Base
        MSG = "Do not change data in a migration. Move it to a one-time rake task in lib/tasks/ and run that " \
              "after the migration. See docs/standards/migrations.md."

        DATA_METHODS = %i[
          create create! save save! update update! update_all update_column update_columns
          insert_all insert_all! upsert_all delete_all destroy_all find_each find_in_batches in_batches
        ].freeze
        SQL_METHODS = %i[execute exec_update exec_insert exec_delete exec_query].freeze
        RESTRICT_ON_SEND = (DATA_METHODS + SQL_METHODS).freeze

        DATA_SQL = /\A\s*(?:UPDATE|INSERT|DELETE)\b/i

        def on_send(node)
          return if SQL_METHODS.include?(node.method_name) && !data_sql?(node.first_argument)

          add_offense(node.loc.selector)
        end
        alias_method :on_csend, :on_send

        private

        # Joins the text of the argument, so a heredoc and a string with #{...} in it are read too.
        def data_sql?(argument)
          argument&.each_node(:str).to_a.map(&:value).join.match?(DATA_SQL)
        end
      end
    end
  end
end
