module RuboCop
  module Cop
    module Custom
      # Refuses `save(validate: false)` and `save!(validate: false)`, which skip every validation.
      #
      #   # bad
      #   customer.save(validate: false)
      #
      #   # good: the model names the one rule an import may skip, and the import saves with that name
      #   validates :phone, presence: true, except_on: :import
      #   customer.save(context: :import)
      class NoValidateFalse < Base
        MSG = "Do not pass `validate: false`: it skips every validation. Give the one rule to skip a named " \
              "context (`except_on: :import`) and save with it (`save(context: :import)`). " \
              "See docs/standards/models.md."

        RESTRICT_ON_SEND = %i[save save!].freeze

        def_node_matcher :validate_false, <<~PATTERN
          (call _ _ (hash <$(pair (sym :validate) false) ...>))
        PATTERN

        def on_send(node)
          validate_false(node) { |pair| add_offense(pair) }
        end
        alias_method :on_csend, :on_send # `customer&.save(...)`
      end
    end
  end
end
