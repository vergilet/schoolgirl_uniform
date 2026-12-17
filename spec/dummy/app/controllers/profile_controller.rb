class ProfileController < ApplicationController
  include SchoolgirlUniform::Wizard

  def finish
    render plain: "Saved #{finished_identifier[:kind]} #{finished_identifier['username']}"
  end
end
