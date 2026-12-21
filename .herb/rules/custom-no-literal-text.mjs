// Refuses text typed into the HTML of a view. Text that a visitor reads comes from config/locales/, so
// it can be changed or translated without a change to the view.
//
//   bad:   <h1>Customers</h1>
//   good:  <h1><%= t(".title") %></h1>
//
// It checks the text between tags. It does not check attributes such as title="...", or a string inside
// an ERB tag such as <%= "Customers" %>.
//
// The rule imports nothing. Herb runs through npx, and a rule file in this repo cannot load the
// @herb-tools/linter package from npx's own folder.

// Words that are the same in every language, such as your product's name.
const ALLOWED_WORDS = ["Proofapp"]

const ENTITY = /&#?\w+;/g // such as &copy; or &#169;
const WORD = /[\p{L}\p{N}]+/gu
const LETTER = /\p{L}/u

function isLiteralText(content) {
  const words = content.replace(ENTITY, " ").match(WORD) ?? []
  return words.some((word) => LETTER.test(word) && !ALLOWED_WORDS.includes(word))
}

export default class NoLiteralText {
  static type = "parser"
  static ruleName = "custom-no-literal-text"

  get ruleName() {
    return NoLiteralText.ruleName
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
    if (node.type === "AST_HTML_TEXT_NODE" && isLiteralText(node.content)) offenses.push(this.offense(node))

    for (const child of node.compactChildNodes()) this.walk(child, offenses)
  }

  offense(node) {
    return {
      rule: this.ruleName,
      code: this.ruleName,
      source: "Herb Linter",
      message:
        `Move the text "${node.content.trim()}" to config/locales/ and show it with \`t(".key")\`. ` +
        "See docs/standards/views.md.",
      location: node.location,
    }
  }
}
