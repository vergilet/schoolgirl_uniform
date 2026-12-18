# Changelog

## 3.3.0

### Added
- `finish_with user` in `save!`, and `finished_result` in the controller, which returns what was passed: records come back as records, loaded again (nil if deleted since), hashes and arrays keep their shape, and strings, numbers and booleans are as passed. Records are kept in the session as their GlobalID, so it stays small. A form field can't clash with `finish_with`, as it could with `identifier`.
- `finished_result` raises `SchoolgirlUniform::ResultNotSet` when the wizard was finished but `save!` didn't call `finish_with`, or passed it nil (e.g. a record that wasn't saved).
- API clients get `result` once the last step is saved, with records as their ids.

### Fixed
- `self.identifier = user` passed the record's `to_param`, so for models whose `to_param` is a slug (e.g. FriendlyId), `finish` found nothing and sent the user back to the first step. Records are passed by their primary key now, and `finish_with` uses their GlobalID.

### Changed
- Depends on the `globalid` gem (part of Rails; apps with Active Job already have it). The gem sets it up itself in apps without Active Job.

### Deprecated, to be removed in 4.0
- `self.identifier =` and `@identifier =` in `save!`: call `finish_with`.
- `finished_identifier`: use `finished_result`, which gives records rather than ids.
- The `identifier` key of the API's last response (still sent, as in 3.2): read `result`.
- `SchoolgirlUniform::IdentifierNotSet`, now an alias of `ResultNotSet`.

For wizards finished with 3.2 before the upgrade, `finished_identifier` still returns the id; `finished_result` returns nil (it can't tell an id's model), so `finish` sends the user to the wizard instead of failing on a string.

## 3.2.0

### Added
- `self.identifier = user` in `save!`: a misspelt `self.identifer =` raises `NoMethodError`, where a misspelt `@identifer =` went unnoticed. A record is passed as its id, also inside a hash or array (`{ user: user }`), which before put the whole record in the session. `@identifier =` still works.
- `finished_identifier` raises `SchoolgirlUniform::IdentifierNotSet` when the wizard was finished but `save!` set no identifier. Before, it returned nil, and the finish page usually sent the user back to the first step. It still returns nil for someone who hasn't finished the wizard, and finish pages that don't call it are not affected.

### Changed
- Internal tidying, no change in behaviour: the step list of the JSON state is built by `wizard_json_steps` (overridable like `wizard_json_state`), and the purge's lifetime lookup is split in two.

## 3.1.0

### Added
- When saving fails on a field of an earlier step (e.g. `create_contact_info!` raises because the email is taken), the user is taken to that step, with the error shown. API clients get that step in the `422`. Errors of associated records (`contact_info.email`) count for the field of the same name.
- `SchoolgirlUniform.purge_expired_drafts` and `bin/rails schoolgirl_uniform:purge_drafts` delete expired drafts of the `:database` store. They use the longest `expires_in` your wizards are configured with, so no wizard loses answers it would still read. The `database_storage` generator says how to schedule it.
- Every validation macro in a `step` block (`with_options`, `validates_with`, `validates_presence_of`, ...) is now scoped to the step, not just `validates` and `validate`. A method defined in a step block now belongs to the form (before, it silently went to an internal object); methods are still best defined outside the block, under `private`.
- Active Record is optional: without it, `save!` runs without a transaction.

### Fixed
- A hash field resubmitted without some of its keys kept the old keys in the stored answers.
- The Redis store failed to write with `expires_in: nil`.
- A step whose name matched an existing method (`present`, `blank`, ...) ran its validations on every step. Such names now raise an error.
- `save!` raising `ActiveModel::ValidationError` for the form itself never returned.
- `furthest_step` (and so `step_reachable?` and the JSON state) cleared the form's errors and flipped its step while checking. Steps are now checked on a copy of the form.
- Errors copied from a failed record lost their type (`:taken` became the message text), so `errors.details` and `errors.of_kind?` didn't work. They are now imported whole.
- The form was loaded, and the store read, before every action of a wizard controller, including `finish` and the app's own actions. Now only before `show` and `current`.
- `schoolgirl_uniform:install Admin::Survey` generated a controller Rails couldn't load. Namespaced names are now refused with a message.
- Generated stylesheet: checkboxes and radio buttons were stretched to full width with their labels on separate lines, textareas were unstyled, and many steps overflowed narrow screens. The default colours now meet WCAG AA contrast (4.5:1). Apps keep their copy of the stylesheet; generate a new one to get these.

### Changed
- The default `show` view uses `form_with` (same markup) and no longer needs a spacer element to keep the Next button on the right.
- The generated form uses Rails validations (`format:`, `length:`) instead of hand-written ones, with its one custom check as a private method.

### Deprecated
- `form.next_step` and `form.previous_step`, which move the form to another step. Use `form.steps[form.current_step_index + 1]` (or `- 1`) for a step's name. They will be removed in 4.0.

## 3.0.0

### Added
- Step titles and descriptions are translatable: `schoolgirl_uniform.steps.<form>.<step>.title` and `.description` in your locale files, with subclassed forms falling back to their parent's keys. They follow the request's locale in the step indicator and the JSON API. `step ... title:, description:` is the default text when there is no translation.
- `Form.step_title(step)` and `Form.step_description(step)` on the form class.

### Removed (breaking)
- `steps_details`. A form that defines it now raises an error at boot that says how to move its titles. Use `step :name, title:, description:` or translations instead, and `form.step_title` / `form.step_description` in views.
- The 1.x compatibility layer, deprecated in 2.0: `SchoolgirlUniform::BaseController`, `Carrier` and `form_carrier`, the `current` and `previous` routes, `params[:identifier]` in `finish`, and the `initialize_form` / `paths` overrides. See "Upgrading to 3.0" in the README.

### Changed
- A step without a title shows its name humanized ("Contact info"), not as written (`contact_info`).

## 2.0.0

### Changed (breaking)
- Wizards are now a concern: `class CatgirlsSurveyController < ApplicationController; include SchoolgirlUniform::Wizard; end`, so the app's layout, authentication and error handling apply. `SchoolgirlUniform::BaseController` remains for 1.x apps and is deprecated.
- The step comes from the URL (`/catgirls-survey/:step`) instead of being stored in the session. A step opens once every step before it is valid. This fixes browser back/forward, several open tabs, and Turbo prefetching the old state-changing `previous` link on hover. The `previous` action and the hidden `step` field are no longer needed.
- `/catgirls-survey` resumes at the furthest step the user may open instead of starting over.
- URLs use hyphens: generated routes set `path: 'catgirls-survey'`, and step names are dasherized (`contact_info` is `/contact-info`; the underscore form still works). Route helper names are unchanged.
- Default views moved from `schoolgirl_uniform/base` to `schoolgirl_uniform/wizard`, and they no longer style `body`.
- Deprecated, to be removed in 3.0: `BaseController`, `form_carrier`, `Carrier`, the `previous` route, `params[:identifier]` in `finish`, and overriding `initialize_form` or `paths`.

### Added
- Pluggable storage: keep answers in the session (default), `Rails.cache`, Redis, a database table (`rails generate schoolgirl_uniform:database_storage`) or a custom store, per controller with `wizard_storage` or app-wide with `SchoolgirlUniform.storage`. Non-session stores get encrypted, signed answers and the session only holds a token, so the 4 KB cookie limit no longer applies.
- `wizard_step_partial(step)` to render step partials from another folder.
- `step :name, title:, description: do ... end` declares a step with its own attributes and validations; only the current step's attributes are accepted when it is submitted. `steps %w[...]` still works.
- `sensitive :password`: kept when resubmitted blank, so going back a step doesn't mean retyping a password, and left out of JSON responses.
- JSON API: wizards answer JSON when asked (`Accept: application/json`) and in `ActionController::API` controllers, with an `X-Wizard-Token` header for non-session stores. See the "JSON API" wiki page.
- `rails generate schoolgirl_uniform:install NAME --api` generates an API wizard: form, API controller, routes and the drafts table. It is the default in API-only apps.
- Button labels and the generated finish page are translatable (`schoolgirl_uniform.back`, `.next`, `.submit`, `.finish.*`), with English defaults. The finish page links to `/` instead of starting the form again.
- Step descriptions are shown in the default step indicator; `steps_details` may return `{ title:, description: }` hashes, as the wiki documented.

### Changed
- Styles moved from inline `<style>` tags into `app/assets/stylesheets/schoolgirl_uniform.css`, added by the generator. Rules are wrapped in `:where()` (zero specificity) so app styles always win, classes use the `su-` prefix, and colours are CSS variables. Before, app stylesheets could not override the inline rules, and generic classes such as `.form-group` collided with CSS frameworks.
- The engine's default views are unstyled, and the generator copies them, so the markup lives in one place.
- The generated example runs in any app: it no longer needs `User`, `PersonalDetail` and `ContactInfo` models (its `save!` is empty, with the multi-model version as a comment).
- Requires Ruby >= 3.2 and Rails >= 7.1 (`actionpack`, `activemodel`, `railties` are now declared dependencies).
- The test suite runs a real Rails app; CI moved from Travis to GitHub Actions.

### Security
- Steps can no longer be skipped: the `step` param is ignored and a step only opens once every step before it is valid.
- Every step is validated again before `save!`, so earlier answers cannot be changed to invalid values on the last step.
- `SchoolgirlUniform::BaseController` always enables CSRF protection (`protect_from_forgery with: :exception`).
- Generated `finish` reads the result from the session (`finished_identifier`) instead of `params[:identifier]`, so users cannot view other users' results by changing the URL.
- Only record validation errors are shown to users when saving fails; other exceptions are raised (after rollback) instead of having their messages shown on the form.

### Fixed
- Arrays and hashes submitted for an attribute were dropped; they are now accepted.
- A hash identifier (e.g. `{ user_id:, contact_info_id: }`) reached `finish` as a query string; `finished_identifier` now returns the hash.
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

## 1.0.1
- Fix styles for wizard.
