require "rubocop/cop/rails/default_scope"

module RuboCop
  module Cop
    module Custom
      # Refuses `default_scope`. The rule is RuboCop's own, Rails/DefaultScope. standard-rails switches it off,
      # and StandardRB does not let a settings file switch it on again, so this class adds it as a rule of ours.
      #
      #   # bad
      #   default_scope { where(archived: false) }
      #
      #   # good
      #   scope :active, -> { where(archived: false) }
      class NoDefaultScope < Rails::DefaultScope
        MSG = "Do not use `default_scope`: it changes every query, also the ones nobody meant to change. " \
              "Write a named scope and call it where it is needed."
      end
    end
  end
end
