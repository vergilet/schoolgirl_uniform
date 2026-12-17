class SurveyForm
  include SchoolgirlUniform::Uniformable

  attribute :name, :string
  attribute :age, :integer
  attribute :email, :string

  steps %w[first second contact_info]

  def self.steps_details
    { first: "Who", second: "Age", contact_info: "Contact" }
  end

  validates :name, presence: true, if: :first?
  validates :age, numericality: { greater_than_or_equal_to: 18 }, if: :second?
  validates :email, presence: true, if: :contact_info?

  def save!
    user = User.create!(name: name, age: age, email: email)
    @identifier = user.id
  end
end
