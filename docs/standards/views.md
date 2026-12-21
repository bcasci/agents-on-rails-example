---
description: Read when you write or change a view, a helper, or text that a visitor reads.
---

# Views

## Rules

1. Text that a visitor reads comes from `config/locales/`, through `t(".key")`. Nobody has to search the views to change or translate a sentence. The custom linter rule `custom-no-literal-text` refuses text typed between tags. A word that is the same in every language, such as the product's name, goes in `ALLOWED_WORDS` in that rule's file.
2. An output tag (`<%= %>`) never starts with `if`, `unless` or `case`. Such a tag hides a decision in the middle of the markup. The custom linter rule `custom-no-conditional-in-output-tag` refuses it.

## Decision points

### A value that depends on a state

- The value is text: one translation per state, `t(".status.#{order.status}")`.
- The value is something else, such as a CSS class: a helper in `app/helpers/`.
- Different markup per state: an `if` in its own tag (`<% if %>`), around the markup.

## Example

The code below is invented, and is not in this app. It shows the shape of the rules above:

```erb
<h1><%= t(".title") %></h1>
<p class="<%= order_status_class(order) %>"><%= t(".status.#{order.status}") %></p>
```
