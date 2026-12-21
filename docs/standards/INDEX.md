<!-- Written by hand: there is no script yet that builds this index from each standard's description line.
     When you add a standard, add its description line here. -->
# Standards

Before you design or write code, read this list and open each standard your change touches.

| When to read it | Read |
| --- | --- |
| Read to decide the layer of each part of a change (model, controller, view, job, lib) before you write code. | `placement.md` |
| Read when you write or change a model, a validation, a scope or a callback, or code that saves a record. | `models.md` |
| Read when you write a migration, or change data that is already in the database. | `migrations.md` |
| Read when you write or change a view, a helper, or text that a visitor reads. | `views.md` |
| Read when you write, plan or review a test, to decide which change needs one, its cases and its tier. | `testing.md` |
| Read when you add, change or test a hook, a script in bin/, a custom linter rule or config/harness.yml. | `harness.md` |
