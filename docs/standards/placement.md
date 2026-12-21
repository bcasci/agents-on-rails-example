---
description: Read to decide the layer of each part of a change (model, controller, view, job, lib) before you write code.
---

# Where logic goes

A starting point for the owner to change: the Rails defaults this app uses, written down as rules.

## Rules

1. A business rule lives in a model in `app/models/`, so every caller gets the same answer. A model that is not a database table is a plain Ruby class in `app/models/` too.
2. A controller reads params, checks who may act, calls the model and renders or redirects. It holds no business rule.
3. A view shows what the controller gives it. It runs no query; a helper or the model formats a value.
4. Slow or retried work, such as sending mail or calling another service, runs in a job in `app/jobs/` (Solid Queue).
5. Code shared by two or more models or controllers goes in a concern. Code that knows nothing of this app goes in `lib/`.

## Decision points

### A model method or a new class

Start with a method on the model that owns the data. Move it to its own class in `app/models/` when it needs more than one model, or grows past one screen.

## Example

The code below is invented, and is not in this app. It shows the shape of the rule above:

```ruby
# app/controllers/projects_controller.rb: the controller calls the model's rule.
def archive
  @project.archive!
  redirect_to projects_path, notice: "Archived."
end
```
