# Data and backend units (2026-12-21)

Aydin asked for backend, SQL, queries, and databases from more sources than the Claude guides (issue #261). Choices made while adding the four units. Each is the simplest option that fit; change any of them.

- **Where they go.** After "APIs and data" (unit 6) and before system design, as `s07` to `s10`. The old `s07` to `s12` became `s11` to `s16`, because the path sorts units by id. No released app has progress on the old ids.
- **Basic SQL, any database.** Queries run on SQLite in the pipeline, and lessons cite the PostgreSQL docs. Queries whose rows differ between the two (such as selecting a column that is not grouped) are left out.
- **No setup or driver code.** Lessons do not teach one framework or library. Code samples are short JavaScript, like in the other units.
- **Not covered yet:** window functions, subqueries, full-text search, NoSQL databases, and OAuth. They fit in later units.
