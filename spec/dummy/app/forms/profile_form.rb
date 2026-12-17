class ProfileForm
  include SchoolgirlUniform::Uniformable

  class << self
    attr_accessor :last_saved
  end

  step :account, title: "Account", description: "How you sign in" do
    attribute :username, :string
    attribute :password, :string
    sensitive :password

    validates :username, presence: true
    validates :password, length: { minimum: 3 }
  end

  step :interests, title: "Interests" do
    attribute :tags
    attribute :settings

    validates :tags, presence: true
  end

  def save!
    self.class.last_saved = attributes.except("step")
    self.identifier = { username: username, kind: "profile" }
  end
end
