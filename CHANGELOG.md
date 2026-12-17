# Changelog

## Unreleased

### Changed (breaking)
- Wizards are now a concern: `class CatgirlsSurveyController < ApplicationController; include SchoolgirlUniform::Wizard; end`, so the app's layout, authentication and error handling apply. `SchoolgirlUniform::BaseController` remains for 1.x apps and is deprecated.
- The step comes from the URL (`/catgirls_survey/:step`) instead of being stored in the session. A step opens once every step before it is valid. This fixes browser back/forward, several open tabs, and Turbo prefetching the old state-changing `previous` link on hover. The `previous` action and the hidden `step` field are no longer needed.
- `/catgirls_survey` resumes at the furthest step the user may open instead of starting over.
- Default views moved from `schoolgirl_uniform/base` to `schoolgirl_uniform/wizard`, and they no longer style `body`.
- Deprecated, to be removed in 3.0: `BaseController`, `form_carrier`, `Carrier`, the `previous` route, `params[:identifier]` in `finish`, and overriding `initialize_form` or `paths`.

### Security
- Steps can no longer be skipped: the `step` param is ignored and the step is kept on the server.
- Every step is validated again before `save!`, so earlier answers cannot be changed to invalid values on the last step.
- `SchoolgirlUniform::BaseController` always enables CSRF protection (`protect_from_forgery with: :exception`).
- Generated `finish` reads the result from the session (`finished_identifier`) instead of `params[:identifier]`, so users cannot view other users' results by changing the URL.
- Only record validation errors are shown to users when saving fails; other exceptions are raised (after rollback) instead of having their messages shown on the form.

### Fixed
- The gem failed to load once installed: `lib/schoolgirl_uniform.rb` required files by a path relative to the working directory.
- Engine classes are now at Zeitwerk-compatible paths, so apps with `eager_load` (production) boot.
- `BaseController` referenced a missing `BaseForm`; the form class is now inferred from the controller (`CatgirlsSurveyController` → `CatgirlsSurveyForm`) and can be overridden with `wizard_form_class`.
- `BaseController#reset_session` overrode Rails' own `reset_session`.
- Invalid steps render with status 422, so forms work with Turbo.
- Posting without a session or without form params no longer raises.
- Stale sessions (removed attributes or steps after a deploy) no longer raise.
- Adding errors to the form inside `save!` now rolls back the transaction.
- Back/next links work without overriding `paths`.
- Step partials of namespaced controllers are looked up under `controller_path`.
- Engine default views include `_form_errors`, and inline `<style>` tags carry the CSP nonce.
- Generated form: custom validations no longer crash on blank values; records are saved with their own validations.

### Changed
- Requires Ruby >= 3.1 and Rails >= 7.1 (`actionpack`, `activemodel`, `railties` are now declared dependencies).
- The test suite runs a real Rails app; CI moved from Travis to GitHub Actions.

## 1.0.1
- Fix styles for wizard.
