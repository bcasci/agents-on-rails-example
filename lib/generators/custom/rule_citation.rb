module Custom
  module Generators
    # A pointer to one rule in a standards document, written path#id, such as
    # docs/standards/models.md#scopes. The ID is a custom anchor on the line above the rule:
    #
    #   <a name="scopes"></a>
    #   ## A query that has a name is a scope
    #
    # The heading can be reworded, and the citation keeps working.
    class RuleCitation
      # Rails prints this error's message with no backtrace, and the command exits with status 1.
      class NotFound < Thor::Error; end

      FORMAT = /\A(?<path>[^#\s]+\.md)#(?<id>[a-z0-9-]+)\z/
      ANCHOR = /<a (?:name|id)="([^"]+)">/
      CODE_BLOCK = /^```.*?^```/m

      attr_reader :path, :id

      def initialize(text, root:)
        @text = text
        @root = root
        @path, @id = text.to_s.match(FORMAT)&.captures
      end

      # Raises NotFound, with the fix, unless the document exists and has the ID.
      def verify!
        fail_with "Write it as path#id, such as docs/standards/models.md#scopes." unless path
        fail_with "The file #{path} does not exist." unless File.file?(document)
        fail_with "#{path} has no rule with the ID \"#{id}\". Its IDs: #{ids.join(", ")}." unless ids.include?(id)
      end

      private

      def document = File.join(@root, path)

      # An anchor inside a code block is an example, not a rule.
      def ids = File.read(document, encoding: "UTF-8").gsub(CODE_BLOCK, "").scan(ANCHOR).flatten

      def fail_with(reason)
        raise NotFound, "Rule not found: \"#{@text}\". #{reason} " \
                        "Fix the citation, or add the rule to the document. No file was written."
      end
    end
  end
end
