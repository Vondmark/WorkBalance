# WorkTimeBalance monorepo

Use one Git repository at this root. Read the relevant platform guide before editing.

- `ios/AGENTS.md` covers the Xcode app, widget and tests.
- `android/AGENTS.md` covers the future Android app.
- Keep `index.html`, `privacy-policy.html`, `styles.css` and `icon.png` at the root. Check relative links after site edits.

Keep platform code and build outputs separate. Avoid changing the other platform for a platform-specific task.
When work-time rules change, document the expected results with test cases that both platforms can use.
Preserve local user data and keep signing credentials out of Git.

Run the affected platform's checks and report any skipped checks. Review the Git diff for generated files and unrelated changes.
