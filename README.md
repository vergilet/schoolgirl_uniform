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

:feet: Multistep form concept for Rails projects. Allows to create complex forms for a few models simultaneously. Supports selectable per step validations without data persistence into db.
> Answers are kept in the session until the last step is saved. Cookie sessions are limited to 4 KB, so for bigger forms use a cache, Redis or the database instead: see [Storage](#storage).

<br>

### Installation

To start using it just add this line to your application's Gemfile:

```ruby
gem 'schoolgirl_uniform'
```
<br>

Then you need to generate scaffold for future multistep form:

```ruby
$ rails generate schoolgirl_uniform:install CatgirlsSurvey
```

> You can also use snake case, so `catgirls_survey` would be identical to `CatgirlsSurvey` and will generate the same output during scaffolding.

It creates the form, controller, views, routes and a stylesheet. Start the server and open `/catgirls-survey`: the example works as generated. Its `save!` is empty, so replace it with your own records (see step 2 below).

<br>

### Usage and Config

To achieve working multistep form you need to configure FVC:

- :womans_clothes: [**Form**](#womans_clothes-form)

- :dress: [**View**](#dress-view)

- :school_satchel: [**Controller**](#school_satchel-controller)
<hr>

<p align="center">
  <a href="#">
    <img align="center" width="75%" src="https://user-images.githubusercontent.com/2478436/210439098-6230592e-4e94-4236-88e6-70d162d5369a.png"/> 
  </a>
</p>

### :womans_clothes: Form
    e.g. CatgirlsSurveyForm - app/forms/catgirls_survey_form.rb

<br>

#### 1. Declare each step with its fields and validations:

  ```ruby
  class CatgirlsSurveyForm
    include SchoolgirlUniform::Uniformable

    step :first, title: 'Credentials' do
      attribute :username, :string
      attribute :password, :string
      sensitive :password

      validates :username, presence: true, length: 3..10
      validate :custom_username_validation
    end

    step :second, title: 'Personal Details', description: 'About you' do
      attribute :date_of_birth, :date
      attribute :gender,        :string

      validates :date_of_birth, presence: true
    end

    step :third, title: 'Contact Information' do
      attribute :email,        :string
      attribute :phone_number, :string

      validates :email, presence: true
    end
  end
  ```
Steps are shown in the order they are declared. A step's validations only run on that step, and only the step's own fields are accepted when it is submitted.

`sensitive` attributes (such as passwords) keep their stored value when resubmitted blank, so users who go back a step don't have to retype them, and are left out of JSON responses. In views, use `password_field` for them: it always renders empty.

:blue_book: How to [customize steps titles and descriptions](https://github.com/vergilet/schoolgirl_uniform/wiki/1.-Decorate-steps) \
:blue_book: Different types and [how to use `Array`, `Hash` and custom types](https://github.com/vergilet/schoolgirl_uniform/wiki/4.-Array-and-Hash-and-other-custom-types)

<details>
<summary>The 1.x style still works: <code>steps</code> plus <code>if: :first?</code> validations</summary>

  ```ruby
  attribute :username, :string
  attribute :date_of_birth, :date

  steps %w[first second]

  def self.steps_details
    { first: 'Credentials', second: { title: 'Personal Details', description: 'About you' } }
  end

  with_options if: :first? do |step|
    step.validates :username, presence: true
  end
  ```
  Forms written this way accept every field on every step.
</details>

<br>

#### 2. Inside `save!` method build your records, set them with form attributes and save.
  
  ```ruby
  def save!
    user.save!
    personal_detail.save!
    contact_info.save!

    @identifier = user.id
  end
  ```
`save!` runs in a transaction, and every step is validated again before it is called. If a record raises `ActiveRecord::RecordInvalid`, or you add errors to the form inside `save!`, everything is rolled back and the errors are shown on the form. Other exceptions are raised as usual.
:blue_book: Check more [complex examples and how to read them on the controller](https://github.com/vergilet/schoolgirl_uniform/wiki/5.-Returning-Complex-Results). 

<br>

### :dress: View
 - Scaffolding will generate example structure of view files:
    - _show.html.erb_
    - _finish.html.erb_
    - __wizard.html.erb_
    - __form_errors.html.erb_
    
    and steps/:
    - __first.html.erb_
    - __second.html.erb_
    - __third.html.erb_

    and _app/assets/stylesheets/schoolgirl_uniform.css_

:exclamation: Please notice that **_show_** and **_finish_** are action views, others are partials. \
:art: The views are yours to change. Without them the gem falls back to unstyled defaults.

#### :art: Styles

Every rule in `schoolgirl_uniform.css` is wrapped in `:where()`, so it has zero specificity and any rule of yours wins, whatever order the files load in. Classes start with `su-`. Change the look with variables:

```css
.su-wizard { --su-accent: rebeccapurple; --su-radius: 0; }
.su-field { margin-bottom: 8px; }
```

Rails 8 layouts (`stylesheet_link_tag :app`) and Sprockets' `require_tree .` load the file automatically. With another setup, link it yourself (`stylesheet_link_tag "schoolgirl_uniform"`) or delete it and use your own CSS framework.
<br>

#### :infinity: Steps

By default Scaffolding generates 3 steps, but you can modify, delete or add new steps. \
Just make sure that steps are **__partials_** and match corresponded names inside **_Form_** (e.g. CatgirlsSurveyForm): 

  ```ruby
  # app/views/catgirls_survey/steps/_first.html.erb
  
  <%= form.label :username %>
  <%= form.text_field :username %>
  <br>
  <%= form.label :password %>
  <%= form.text_field :password %>
  ```
<br>

### :school_satchel: Controller
    e.g. CatgirlsSurveyController - app/controllers/catgirls_survey_controller.rb

Any controller can be a wizard: inherit from your `ApplicationController` (so your login checks, layout and error handling apply) and include the concern.
```ruby
class CatgirlsSurveyController < ApplicationController
  include SchoolgirlUniform::Wizard

  def finish
    @record = User.find_by(id: finished_identifier)
    redirect_to action: :show unless @record
  end
end
```
`finished_identifier` is the `identifier` you set in `.save!`. It is read from the session, so users only see their own result.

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
:blue_book: Check more [complex examples and how to read them on the controller](https://github.com/vergilet/schoolgirl_uniform/wiki/5.-Returning-Complex-Results). 

<br>

## Translations

Button labels and the generated finish page's texts come from I18n. Override them in your locale files:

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

<br>

## API

To use a wizard from your own front end or a mobile app, generate an API wizard:

```sh
bin/rails generate schoolgirl_uniform:install Signup --api
bin/rails db:migrate
```

It creates the form, an `ActionController::API` controller at `/api/signup`, its routes, and the table where answers are kept between steps. No views. (In apps made with `rails new --api`, `--api` is the default.)

`GET /api/signup` returns the current step, the steps with their titles, the fields to show and the answers so far. `POST /api/signup/:step` returns the next step, `422` with errors, or `201` with the `identifier` once saved.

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

Except for `:session`, the session only holds a random token, and the answers are encrypted and signed (with a key derived from `secret_key_base`) before they reach the store, so passwords and other answers aren't readable there.

For `:database`, create the table first:

```bash
bin/rails generate schoolgirl_uniform:database_storage
bin/rails db:migrate
```

Expired drafts are ignored. Delete them from time to time, e.g. in a recurring job: `SchoolgirlUniform::Storage::Database.new(expires_in: 7.days).purge_expired`.

A custom store is any object (or a class, built with the given options) that responds to `read(key)`, `write(key, value)` and `delete(key)`. Values are encrypted strings:

```ruby
class MemcachedStore
  def initialize(client:) = @client = client
  def read(key) = @client.get(key)
  def write(key, value) = @client.set(key, value, 1.day.to_i)
  def delete(key) = @client.delete(key)
end

wizard_storage MemcachedStore, client: Dalli::Client.new
```

<br>

## Upgrading from 1.x

Controllers that inherit from `SchoolgirlUniform::BaseController` keep working with their old routes and views. To move to the new setup:

1. Change the controller to `class CatgirlsSurveyController < ApplicationController` with `include SchoolgirlUniform::Wizard`, and delete its `initialize_form` and `paths` methods (they are no longer called; Rails logs a deprecation warning while they exist).
2. Replace its routes with the ones above.
3. In `show.html.erb`, use `wizard_step_path(@form.current_step)` and `wizard_previous_step_path` instead of `form_carrier`, use `wizard_param_key` for the form name, and remove the hidden `step` field. Remove the `body { ... }` styles, since the page now renders inside your layout.
4. In `finish`, load the record with `finished_identifier` instead of `params[:identifier]`.

`BaseController`, `form_carrier`, the `previous` route and `params[:identifier]` will be removed in 3.0.

<br>

## Requirements

Ruby 3.2+ and Rails 7.1+ (Active Record is needed to save the form).

<br>

## Development

```bash
bundle install
bundle exec rspec
```
Run against another Rails version with `RAILS_VERSION=7.2 bundle update && RAILS_VERSION=7.2 bundle exec rspec`.

<br>

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/vergilet/schoolgirl_uniform
    
Feel free to contribute:
1. Fork it (https://github.com/vergilet/schoolgirl_uniform/fork)
2. Create your feature branch (git checkout -b my-new-feature)
3. Commit your changes (git commit -am 'Add some feature')
4. Push to the branch (git push origin my-new-feature)
5. Create new Pull Request



## License
The gem is available as open source under the terms of the MIT License.

Copyright © 2016 Yaro.

[![GitHub license](https://img.shields.io/badge/license-MIT-brightgreen)](https://raw.githubusercontent.com/vergilet/schoolgirl_uniform/master/LICENSE)

