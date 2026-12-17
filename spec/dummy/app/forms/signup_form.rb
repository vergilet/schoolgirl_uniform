# Saves a User whose email must be unique, to show where save! errors go.
class SignupForm
  include SchoolgirlUniform::Uniformable

  step :account do
    attribute :email, :string
    validates :email, presence: true
  end

  step :details do
    attribute :age, :integer
    validates :age, presence: true
  end

  def save!
    @identifier = User.create!(email: email, age: age).id
  end
end
