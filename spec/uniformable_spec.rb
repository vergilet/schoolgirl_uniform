# frozen_string_literal: true

require "spec_helper"

RSpec.describe SchoolgirlUniform::Uniformable do
  let(:form) { SurveyForm.new }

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

    it "uses step details for titles, falling back to the step name" do
      expect(form.step_title("second")).to eq("Age")

      klass = Class.new do
        include SchoolgirlUniform::Uniformable
        def self.name = "PlainForm"
        steps :one, :two
      end
      expect(klass.new.step_title("two")).to eq("two")
    end

    it "reads titles and descriptions from steps_details hashes" do
      klass = Class.new do
        include SchoolgirlUniform::Uniformable
        steps %w[first second third]

        def self.steps_details
          { first: "Credentials", second: { title: "Personal" }, third: { title: "Contact", description: "Some info" } }
        end
      end
      form = klass.new
      expect(form.steps.map { |s| [form.step_title(s), form.step_description(s)] })
        .to eq([["Credentials", nil], ["Personal", nil], ["Contact", "Some info"]])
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

  describe "navigation" do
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

    it "saves and exposes the identifier" do
      expect(form.save_form!).to be(true)
      expect(form.identifier).to eq(User.last.id)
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
