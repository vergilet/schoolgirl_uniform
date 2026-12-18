<p align="right">
  <a href="https://rubygems.org/gems/schoolgirl_uniform"><img align="right" src="https://user-images.githubusercontent.com/2478436/51829691-c55cc000-22f6-11e9-99a5-42f88a8f2a55.png" width="56" height="56" /></a>
</p>
<p align="center">
  <a href="#">
    <img align="center" width="75%" src="https://user-images.githubusercontent.com/2478436/210048098-9d09b442-f057-42e1-b77b-94277928e452.png"/> 
  </a>
</p>
<br>

# Schoolgirl Uniform

<p align="right">
  <a href="#schoolgirl-uniform">
    <img align="right" width="30%" src="https://user-images.githubusercontent.com/2478436/210023063-339c9be3-5ac3-4d9b-87a1-60d1d8462861.png"/> 
  </a>
</p>

:feet: Multistep forms (wizards) for Rails. One form object can fill several models at once, each step has its own fields and validations, and nothing is written to the database until the last step is submitted. Use the generated views, your own, or the JSON API from your own front end.
> Answers are kept in the session until the last step is saved. Cookie sessions are limited to 4 KB, so for bigger forms use a cache, Redis or the database instead: see [Storage](#storage).

<br>

## Installation

Add the gem to your Gemfile:

```ruby
gem 'schoolgirl_uniform'
```
<br>

Then generate a wizard:

```sh
bin/rails generate schoolgirl_uniform:install CatgirlsSurvey
```

> Snake case works too: `catgirls_survey` generates the same files.

It creates the form, controller, views, routes and a stylesheet. Start the server and open `/catgirls-survey`: the example works as generated. Its `save!` is empty, so replace it with your own records (see step 2 below). For a JSON API instead of views, add `--api` (see [API](#api)).

<br>

## Usage

A wizard has three parts:

- :womans_clothes: [**Form**](#womans_clothes-form)

- :dress: [**View**](#dress-view)

- :school_satchel: [**Controller**](#school_satchel-controller)
<hr>

<p align="center">
  <a href="#">
    <img align="center" width="75%" src="https://user-images.githubusercontent.com/2478436/210439098-6230592e-4e94-4236-88e6-70d162d5369a.png"/> 
  </a>
</p>

## :womans_clothes: Form
    e.g. CatgirlsSurveyForm - app/forms/catgirls_survey_form.rb

<br>

### 1. Declare each step with its fields and validations

  ```ruby
  class CatgirlsSurveyForm
    include SchoolgirlUniform::Uniformable

    step :first, title: 'Credentials' do
      attribute :username, :string
      attribute :password, :string
      sensitive :password

      validates :username, presence: true, length: 3..10, format: { without: /[@#?]/ }
      validates :password, length: { minimum: 3 }
    end

    step :second, title: 'Personal Details', description: 'About you' do
      attribute :date_of_birth, :date
      attribute :gender,        :string

      validates :date_of_birth, presence: true
      validate :must_be_adult
    end

    step :third, title: 'Contact Information' do
      attribute :email,        :string
      attribute :phone_number, :string

      validates :email, presence: true
    end

    private

    def must_be_adult
      return if date_of_birth.blank? || date_of_birth <= 18.years.ago.to_date

      errors.add(:date_of_birth, 'must show you are 18 or older')
    end
  end
  ```
Steps are shown in the order they are declared. A step's validations (`validates`, `validate`, `with_options` and every other validation macro) only run on that step, and only the step's own fields are accepted when it is submitted. Methods belong to the whole form, not to a step, so define them as usual, under `private`.

Mark passwords and similar fields `sensitive`. When such a field is submitted blank, its stored value is kept, so users who go back a step don't have to retype it, and it is left out of JSON responses. In views, render it with `password_field`, which is always empty.

Titles and descriptions can also be translated: see [Translations](#translations).

:blue_book: How to [customize step titles and descriptions](https://github.com/vergilet/schoolgirl_uniform/wiki/1.-Decorate-steps) \
:blue_book: Different types and [how to use `Array`, `Hash` and custom types](https://github.com/vergilet/schoolgirl_uniform/wiki/4.-Array-and-Hash-and-other-custom-types)

<details>
<summary>Or list the steps without blocks: <code>steps</code> plus <code>if: :first?</code> validations</summary>

  ```ruby
  attribute :username, :string
  attribute :date_of_birth, :date

  steps %w[first second]

  with_options if: :first? do |step|
    step.validates :username, presence: true
  end
  ```
  Forms written this way accept every field on every step. Their step titles come from [translations](#translations), or from the step name ("First").
</details>

<br>

### 2. Build and save your records in `save!`

  ```ruby
  def save!
    user = User.create!(username: username, password: password)
    user.create_personal_detail!(date_of_birth: date_of_birth, gender: gender)
    user.create_contact_info!(email: email, phone_number: phone_number)

    finish_with user
  end
  ```
`save!` is called once every step is valid (each is checked again first), inside a transaction. Read the answers through the form's attributes, and pass what the finish page needs to `finish_with`: a record, several in a hash (`finish_with user: user, contact_info: contact_info`), or any other value.

If a record fails, e.g. `create_contact_info!` raises `ActiveRecord::RecordInvalid` because the email is taken, or you add errors to the form inside `save!`, everything is rolled back. The user is taken to the step with that field (here the contact step), with the error shown. API clients get the same step in a `422`. Other exceptions are raised as usual, so bugs reach your error tracker.

:blue_book: More [complex results, and how to read them in the controller](https://github.com/vergilet/schoolgirl_uniform/wiki/5.-Returning-Complex-Results)

<br>

## :dress: View

The generator creates these views in `app/views/catgirls_survey/`:

- `show.html.erb` and `finish.html.erb`: the pages for a step and for the end
- `_wizard.html.erb`: the step indicator
- `_form_errors.html.erb`: the error list
- `steps/_first.html.erb`, `steps/_second.html.erb`, `steps/_third.html.erb`: one partial per step

and the stylesheet `app/assets/stylesheets/schoolgirl_uniform.css`.

The views are yours to change. If you delete `show`, `_wizard` or `_form_errors`, the gem falls back to its own unstyled versions.

### :art: Styles

Every rule in `schoolgirl_uniform.css` is wrapped in `:where()`, so it has zero specificity and any rule of yours wins, whatever order the files load in. Classes start with `su-`. Change the look with variables:

```css
.su-wizard { --su-accent: rebeccapurple; --su-radius: 0; }
.su-field { margin-bottom: 8px; }
```

Rails 8 layouts (`stylesheet_link_tag :app`) and Sprockets' `require_tree .` load the file automatically. With another setup, link it yourself (`stylesheet_link_tag "schoolgirl_uniform"`), or delete it and use your own CSS framework.

:blue_book: [Customize the step indicator](https://github.com/vergilet/schoolgirl_uniform/wiki/2.-Customize-Wizard), e.g. as a vertical list

### :infinity: Steps

The generator creates 3 steps; change, remove or add as many as you need. Each step in the form needs a partial of the same name in `steps/`, which receives the form builder as `form`:

```erb
<%# app/views/catgirls_survey/steps/_first.html.erb %>
<div class="su-field">
  <%= form.label :username %>
  <%= form.text_field :username %>
</div>

<div class="su-field">
  <%= form.label :password %>
  <%= form.password_field :password %>
</div>
```

<br>

## :school_satchel: Controller
    e.g. CatgirlsSurveyController - app/controllers/catgirls_survey_controller.rb

Any controller can be a wizard: inherit from your `ApplicationController` (so your login checks, layout and error handling apply) and include the concern.

```ruby
class CatgirlsSurveyController < ApplicationController
  include SchoolgirlUniform::Wizard

  def finish
    @record = finished_result
    redirect_to action: :show unless @record
  end
end
```
`finished_result` is what `save!` passed to `finish_with`: the record itself, loaded again, or a hash with records in it (strings, numbers and booleans come back as they were). It is read from the session, so users only see their own result.

It is nil for someone who opens the finish page without finishing the wizard, or if the record was deleted since. If `save!` didn't call `finish_with`, it raises `SchoolgirlUniform::ResultNotSet`, so a forgotten line shows up the first time you finish the wizard. A finish page that doesn't call `finished_result` needs no `finish_with`.

The generated finish page links back to `/`. Point it wherever suits your app, such as `link_to 'View your profile', @record`, or skip the page and `redirect_to` the record from `finish`.

The generator adds these routes:

```ruby
resource :catgirls_survey, path: 'catgirls-survey', controller: 'catgirls_survey', only: :show do
  get :finish
  match ':step', action: :current, via: [:get, :post], as: :step, format: false
end
```
Each step has its own URL, with hyphens instead of underscores: a `contact_info` step is `/catgirls-survey/contact-info` (`/contact_info` works too). Drop `path:` to keep underscores in the URL. A step opens only once every step before it is valid; `/catgirls-survey` resumes at the furthest step the user may open. Answers are kept (see [Storage](#storage)) until the last step is saved.

Views can use `wizard_step_path(step)`, `wizard_previous_step_path` (nil on the first step) and `wizard_param_key`. Override the private `wizard_step_partial(step)` to render step partials from another folder.

The form class is inferred from the controller name (`CatgirlsSurveyController` → `CatgirlsSurveyForm`). Override the private `wizard_form_class` method to use another one.

<br>

## Translations

Button labels and the texts of the generated finish page come from I18n, with English built in. Add your languages, or override the English texts, in your locale files. For example, in Ukrainian:

```yaml
# config/locales/uk.yml
uk:
  schoolgirl_uniform:
    back: "Назад"
    next: "Далі"
    submit: "Надіслати"
    finish:
      title: "Дякуємо!"
      body: "Ваші відповіді надіслано."
      home: "На головну"
```

Step titles and descriptions are looked up under the form's name, so they follow the visitor's locale too:

```yaml
uk:
  schoolgirl_uniform:
    steps:
      catgirls_survey_form:
        first:
          title: "Обліковий запис"
        third:
          title: "Контакти"
          description: "Як з вами зв'язатися"
```

A step without a translation uses the `title:` and `description:` given to `step`, and then its name ("Contact info" for `contact_info`). Subclassed forms use their parent's translations unless they have their own. Field labels and error messages are translated the Rails way, under `activemodel.attributes.catgirls_survey_form` and `activemodel.errors`.

<br>

## API

To use a wizard from your own front end or a mobile app, generate an API wizard:

```sh
bin/rails generate schoolgirl_uniform:install Signup --api
bin/rails db:migrate
```

It creates the form, an `ActionController::API` controller at `/api/signup`, its routes, and the table where answers are kept between steps (schedule its cleanup: see [Deleting expired drafts](#deleting-expired-drafts)). No views. (In apps made with `rails new --api`, `--api` is the default.)

`GET /api/signup` returns the current step, the steps with their titles, the fields to show and the answers so far. `POST /api/signup/:step` returns the next step, `422` with errors, or `201` with the `result` once saved (records as their ids).

There's no session cookie, so the first response includes a random `token`: the key to this person's answers. Clients send it back in an `X-Wizard-Token` header on every request. Signed-in users can be keyed by their id instead.

Any HTML wizard also answers JSON to `Accept: application/json` requests, keeping answers in the session. Those requests need the `X-CSRF-Token` header, like any cookie-based request. The API controller needs none, because the token is a header that browsers never send on their own.

:blue_book: Tokens in depth, every response, and an example client: [JSON API](https://github.com/vergilet/schoolgirl_uniform/wiki/6.-JSON-API)

<br>

## Storage

Answers are kept in the session by default. To keep them elsewhere, choose a store per controller:

```ruby
class CatgirlsSurveyController < ApplicationController
  include SchoolgirlUniform::Wizard
  wizard_storage :cache, expires_in: 2.hours
end
```

or for every wizard, in `config/initializers/schoolgirl_uniform.rb`:

```ruby
SchoolgirlUniform.storage = :database
SchoolgirlUniform.storage_options = { expires_in: 7.days }
```

| Store | Keeps answers in | Options |
|---|---|---|
| `:session` (default) | the Rails session (4 KB with cookie sessions) | |
| `:cache` | `Rails.cache`, so Redis, Memcached or Solid Cache if that is your cache store | `cache:`, `expires_in:` (1 day) |
| `:redis` | Redis, through your own client or `ConnectionPool` | `redis:` (required), `expires_in:` (1 day) |
| `:database` | the `schoolgirl_uniform_drafts` table | `expires_in:` (1 day) |
| any object | wherever you like | |

`expires_in` counts from the last answer, and `expires_in: nil` keeps answers until the wizard is finished.

Except for `:session`, the session only holds a random token, and the answers are encrypted and signed (with a key derived from `secret_key_base`) before they reach the store, so passwords and other answers aren't readable there.

For `:database`, create the table first:

```bash
bin/rails generate schoolgirl_uniform:database_storage
bin/rails db:migrate
```

### Deleting expired drafts

`:cache` and `:redis` expire answers by themselves. With `:database`, an expired draft is no longer read, but its row stays until you delete it. Run this every day, from cron or your job scheduler:

```bash
bin/rails schoolgirl_uniform:purge_drafts
```

or with Solid Queue, in `config/recurring.yml`:

```yaml
purge_wizard_drafts:
  command: "SchoolgirlUniform.purge_expired_drafts"
  schedule: every day at 4am
```

It deletes drafts older than the longest `expires_in` of your `:database` wizards (the global setting and every controller's `wizard_storage`), so no wizard loses answers it would still read. If one of them never expires, nothing is deleted. `SchoolgirlUniform.purge_expired_drafts(older_than: 30.days)` sets the age yourself.

### Custom stores

A custom store is any object (or a class, built with the given options) that responds to `read(key)`, `write(key, value)` and `delete(key)`. Values are encrypted strings:

```ruby
class MemcachedStore
  def initialize(client:)
    @client = client
  end

  def read(key)
    @client.get(key)
  end

  def write(key, value)
    @client.set(key, value, 1.day.to_i)
  end

  def delete(key)
    @client.delete(key)
  end
end

wizard_storage MemcachedStore, client: Dalli::Client.new
```

<br>

## Upgrading to 3.3

The 3.2 way still works until 4.0, with deprecation warnings:

1. In `save!`, replace `self.identifier = user` (or `@identifier = user.id`) with `finish_with user`.
2. In `finish`, replace `User.find_by(id: finished_identifier)` with `finished_result`: it is the record itself.
3. API clients: read `result` instead of `identifier` from the last response.

Someone who finished a wizard just before the upgrade, and opens the finish page after it, gets nil from `finished_result` (3.2 kept only an id), so `finish` sends them to the wizard as usual.

<br>

## Upgrading to 3.0

**From 2.x**, only step titles change. `steps_details` was removed, and a form that still defines it raises an error at boot. Move each title to its step, or to your locale files (see [Translations](#translations)):

```ruby
# 2.x
steps %w[first second]
def self.steps_details
  { first: 'Credentials', second: { title: 'Personal Details', description: 'About you' } }
end

# 3.0
step :first, title: 'Credentials'
step :second, title: 'Personal Details', description: 'About you'
```

Steps without a title now show their name humanized ("Contact info") instead of as written (`contact_info`). If you used `form.steps_details` in your own views, use `form.step_title(step)` and `form.step_description(step)`.

**From 1.x**, `SchoolgirlUniform::BaseController` is gone, so update each wizard. For a big app, upgrading to 2.0 first lets you do it step by step, with deprecation warnings.

1. Change the controller to `class CatgirlsSurveyController < ApplicationController` with `include SchoolgirlUniform::Wizard`, and delete its `initialize_form` and `paths` methods.
2. Replace its routes with the ones above. The `current` and `previous` routes are gone.
3. In `show.html.erb`, use `wizard_step_path(@form.current_step)` and `wizard_previous_step_path` instead of `form_carrier`, use `wizard_param_key` for the form name, and remove the hidden `step` field. Remove the `body { ... }` styles, since the page now renders inside your layout. Or delete the view and use the gem's own.
4. In `save!`, end with `finish_with user` (whatever `finish` needs), and in `finish` read it with `finished_result` instead of `params[:identifier]`.
5. Move the titles from `steps_details`, as above.

<br>

## Requirements

Ruby 3.2+ and Rails 7.1+ (and Rails' `globalid` gem, which apps with Active Job already have). Active Record is optional: with it, `save!` runs in a transaction, and the `:database` store needs it.

<br>

## Development

```bash
bundle install
bundle exec rspec
```
To test against another Rails version: `RAILS_VERSION=7.2 bundle update && RAILS_VERSION=7.2 bundle exec rspec`. The Redis store is also tested against a real server when `REDIS_URL` is set, e.g. `REDIS_URL=redis://localhost:6379/15 bundle exec rspec`.

<br>

## Contributing

Bug reports and pull requests are welcome on [GitHub](https://github.com/vergilet/schoolgirl_uniform/issues).

1. [Fork it](https://github.com/vergilet/schoolgirl_uniform/fork)
2. Create your feature branch (`git checkout -b my-new-feature`)
3. Commit your changes (`git commit -am 'Add some feature'`)
4. Push to the branch (`git push origin my-new-feature`)
5. Open a pull request

<br>

## License

The gem is available as open source under the terms of the MIT License.

Copyright © 2016 Yaro.

[![GitHub license](https://img.shields.io/badge/license-MIT-brightgreen)](https://raw.githubusercontent.com/vergilet/schoolgirl_uniform/master/LICENSE.txt)

