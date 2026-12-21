module RuboCop
  module Cop
    module Custom
      # Refuses `sleep` and `skip` in a test. A sleep makes the test slow and still fails now and then. A
      # skipped test proves nothing.
      #
      #   # bad
      #   sleep 1
      #   skip "fails sometimes"
      #
      #   # good
      #   assert_text "Saved", wait: 5
      class NoSleepOrSkipInTest < Base
        MESSAGES = {
          sleep: "Remove `sleep`. Wait for the result itself (`assert_text \"Saved\", wait: 5`), or move the " \
                 "clock with `travel`. See docs/standards/testing.md.",
          skip: "Remove `skip`. Fix the test or the code it tests; if the behavior is gone, delete the test. " \
                "See docs/standards/testing.md."
        }.freeze

        RESTRICT_ON_SEND = MESSAGES.keys.freeze

        # True for a call with no receiver, and for Kernel.sleep. False for a method of another object,
        # such as `importer.skip(row)`.
        def_node_matcher :test_call?, "(send {nil? (const {nil? cbase} :Kernel)} ...)"

        def on_send(node)
          add_offense(node, message: MESSAGES.fetch(node.method_name)) if test_call?(node)
        end
      end
    end
  end
end
