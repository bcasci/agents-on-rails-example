# Model checklist (app/models)

Standard: `docs/standards/models.md`. Read it before you change a file here. Each rule has an ID you can cite, such as `docs/standards/models.md#validations`.

1. A new model: use the `add-a-model` skill (`.claude/skills/add-a-model/SKILL.md`). It starts from the generator, not from an empty file.
2. A validation: `models.md#validations`. Never save with `validate: false`.
3. A scope: `models.md#scopes`. An association: `models.md#associations`.
4. A callback: read `models.md#callbacks` first.
5. A new column or index: a migration, which follows `docs/standards/migrations.md`.
6. Text or formatting that only a page needs does not go here: `docs/standards/placement.md`.
7. Run the tests of what you changed: `bin/rails test test/models`.
