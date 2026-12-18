# frozen_string_literal: true

require "spec_helper"

RSpec.describe SchoolgirlUniform::Uniformable do
  let(:form) { SurveyForm.new }

  describe "step titles and descriptions" do
    let(:titled) do
      Class.new do
        include SchoolgirlUniform::Uniformable
        def self.name
          "TitledForm"
        end

        step :credentials, title: "Credentials", description: "How you sign in"
        step :contact_info
      end
    end

    it "translates them per locale, from schoolgirl_uniform.steps.<form>.<step>" do
      expect(form.step_title("second")).to eq("Age")
      expect(form.step_description("second")).to eq("You must be 18 or older")
      I18n.with_locale(:uk) { expect(form.step_title("first")).to eq("Хто") }
    end

    it "falls back to the step's title: and description:, then to the humanized step name" do
      expect(titled.step_title("credentials")).to eq("Credentials")
      expect(titled.step_description("credentials")).to eq("How you sign in")
      expect(titled.new.step_title("contact_info")).to eq("Contact info")
      expect(titled.step_description("contact_info")).to be_nil
      I18n.with_locale(:uk) { expect(form.step_title("second")).to eq("Second") }
    end

    it "prefers a translation over title:" do
      I18n.backend.store_translations(:en, schoolgirl_uniform: { steps: { titled_form: { credentials: { title: "Sign in" } } } })
      expect(titled.step_title("credentials")).to eq("Sign in")
      expect(titled.step_description("credentials")).to eq("How you sign in")
    ensure
      I18n.backend.reload!
    end

    it "uses a parent form's translations in subclasses" do
      stub_const("KidSurveyForm", Class.new(SurveyForm))
      expect(KidSurveyForm.step_title("second")).to eq("Age")

      I18n.backend.store_translations(:en, schoolgirl_uniform: { steps: { kid_survey_form: { second: { title: "Years" } } } })
      expect(KidSurveyForm.step_title("second")).to eq("Years")
    ensure
      I18n.backend.reload!
    end

    it "works for anonymous form classes" do
      klass = Class.new do
        include SchoolgirlUniform::Uniformable
        step :one, title: "One!"
        step :two
      end
      expect([klass.step_title("one"), klass.step_title("two")]).to eq(["One!", "Two"])
    end
  end

  describe "steps" do
    it "starts on the first step and defines step predicates" do
      expect(form.current_step).to eq("first")
      expect(form).to be_first
      expect(form).not_to be_second
      expect(form.current_step_index).to eq(0)
    end

    it "falls back to the first step when the stored step no longer exists" do
      expect(SurveyForm.new(step: "removed_step").current_step).to eq("first")
    end

    it "refuses steps_details, removed in 3.0, with directions" do
      expect do
        Class.new do
          include SchoolgirlUniform::Uniformable
          def self.name
            "OldForm"
          end
          steps %w[first]

          def self.steps_details
            { first: "Credentials" }
          end
        end
      end.to raise_error(NotImplementedError, /OldForm\.steps_details was removed.*schoolgirl_uniform\.steps\.old_form/m)
    end

    it "is inherited by subclasses" do
      expect(Class.new(SurveyForm).defined_steps).to eq(%w[first second contact_info])
    end

    it "requires at least one step" do
      expect do
        Class.new do
          include SchoolgirlUniform::Uniformable
          steps []
        end
      end.to raise_error(ArgumentError)
    end
  end

  it "warns that next_step and previous_step will be removed" do
    expect { form.next_step }.to raise_error(ActiveSupport::DeprecationException, /next_step is deprecated/)
    expect { form.previous_step }.to raise_error(ActiveSupport::DeprecationException, /previous_step is deprecated/)
  end

  describe "navigation (deprecated)" do
    around do |example|
      SchoolgirlUniform.deprecator.silence { example.run }
    end

    it "advances only when the current step is valid" do
      form.next_step
      expect(form.current_step).to eq("first")

      form.name = "Ann"
      form.next_step
      expect(form.current_step).to eq("second")
    end

    it "goes back but not before the first step" do
      form.step = "second"
      form.previous_step
      form.previous_step
      expect(form.current_step).to eq("first")
    end

    it "does not advance past the last step" do
      form = SurveyForm.new(step: "contact_info", email: "a@b.c")
      form.next_step
      expect(form).to be_last_step
    end
  end

  describe "#furthest_step and #all_steps_valid? leave the form as it is" do
    it "keeps the form's step and errors when finding the furthest step" do
      form = SurveyForm.new(name: "Ann", step: "contact_info")
      form.errors.add(:email, :taken)

      expect(form.furthest_step).to eq("second")
      expect(form.step).to eq("contact_info")
      expect(form.errors.details).to eq(email: [{ error: :taken }])
    end

    it "only moves the form when a step is invalid" do
      valid = SurveyForm.new(name: "Ann", age: 30, email: "a@b.c", step: "second")
      expect(valid.all_steps_valid?).to be(true)
      expect(valid.step).to eq("second")

      invalid = SurveyForm.new(name: "Ann", step: "contact_info")
      expect(invalid.all_steps_valid?).to be(false)
      expect(invalid.step).to eq("second")
      expect(invalid.errors.attribute_names).to eq([:age])
    end
  end

  describe "#furthest_step and #step_reachable?" do
    it "stops at the first step that is not valid yet" do
      form = SurveyForm.new(name: "Ann", step: "contact_info")
      expect(form.furthest_step).to eq("second")
      expect(form.step_reachable?("second")).to be(true)
      expect(form.step_reachable?(:contact_info)).to be(false)
      expect(form.step_reachable?("unknown")).to be(false)
    end

    it "allows every step once all are valid, leaving the form untouched" do
      form = SurveyForm.new(name: "Ann", age: 20, email: "a@b.c", step: "second")
      expect(form.furthest_step).to eq("contact_info")
      expect(form.current_step).to eq("second")
      expect(form.errors).to be_empty
    end
  end

  describe "#all_steps_valid?" do
    it "keeps the current step when every step is valid" do
      form = SurveyForm.new(step: "contact_info", name: "Ann", age: 20, email: "a@b.c")
      expect(form.all_steps_valid?).to be(true)
      expect(form.current_step).to eq("contact_info")
    end

    it "moves to the first invalid step with its errors" do
      form = SurveyForm.new(step: "contact_info", name: "Ann", age: 3, email: "a@b.c")
      expect(form.all_steps_valid?).to be(false)
      expect(form.current_step).to eq("second")
      expect(form.errors[:age]).to be_present
    end
  end

  describe "#save_form!" do
    let(:form) { SurveyForm.new(step: "contact_info", name: "Ann", age: 20, email: "a@b.c") }

    it "saves and exposes what save! finished with" do
      expect(form.save_form!).to be(true)
      expect(form.finished_with).to eq(User.last)
    end

    it "copies record validation errors onto the form" do
      User.create!(email: "a@b.c")
      expect(form.save_form!).to be(false)
      expect(form.errors.full_messages).to include("Email has already been taken")
    end

    it "rolls back everything when a later record fails" do
      form.define_singleton_method(:save!) do
        User.create!(email: "first@b.c")
        User.create!(email: "first@b.c")
      end
      expect(form.save_form!).to be(false)
      expect(User.count).to eq(0)
    end

    it "rolls back when save! adds errors to the form" do
      form.define_singleton_method(:save!) do
        User.create!(email: "x@b.c")
        errors.add(:base, "Payment declined")
      end
      expect(form.save_form!).to be(false)
      expect(User.count).to eq(0)
      expect(form.errors.full_messages).to eq(["Payment declined"])
    end

    it "lets unexpected exceptions propagate instead of showing them to users" do
      form.define_singleton_method(:save!) do
        User.create!(email: "x@b.c")
        raise NoMethodError, "undefined method for nil"
      end
      expect { form.save_form! }.to raise_error(NoMethodError)
      expect(User.count).to eq(0)
    end

    it "requires save! to be implemented" do
      klass = Class.new do
        include SchoolgirlUniform::Uniformable
        steps :one
      end
      expect { klass.new.save_form! }.to raise_error(NotImplementedError)
    end
  end
end
