// Refuses `if`, `unless` or `case` as the Ruby of an output tag. Such a tag hides a decision in the
// middle of the markup.
//
//   bad:   <%= if order.paid? then "Paid" else "Open" end %>
//   good:  <%= t(".status.#{order.status}") %>
//   good:  <%= order_status_label(order) %>
//
// A ternary (`a ? b : c`) and a trailing `if` (`render "x" if y`) are accepted.
//
// The rule imports nothing. Herb runs through npx, and a rule file in this repo cannot load the
// @herb-tools/linter package from npx's own folder.

const OUTPUT_TAG = /^<%==?$/
const CONDITIONAL = /^\s*(if|unless|case)\b/

export default class NoConditionalInOutputTag {
  static type = "parser"
  static ruleName = "custom-no-conditional-in-output-tag"

  get ruleName() {
    return NoConditionalInOutputTag.ruleName
  }

  get defaultConfig() {
    return { enabled: true, severity: "error", exclude: [] }
  }

  check(result) {
    const offenses = []
    this.walk(result.value, offenses)
    return offenses
  }

  walk(node, offenses) {
    if (!node) return

    const word = OUTPUT_TAG.test(node.tag_opening?.value ?? "") && node.content?.value?.match(CONDITIONAL)?.[1]
    if (word) offenses.push(this.offense(node, word))

    for (const child of node.compactChildNodes()) this.walk(child, offenses)
  }

  offense(node, word) {
    return {
      rule: this.ruleName,
      code: this.ruleName,
      source: "Herb Linter",
      message:
        `Do not put \`${word}\` in an output tag. Move the choice to a helper in app/helpers/, or to one ` +
        "translation per state (`t(\".status.#{order.status}\")`). See docs/standards/views.md.",
      location: node.location,
    }
  }
}
