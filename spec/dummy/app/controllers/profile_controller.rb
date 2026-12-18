class ProfileController < ApplicationController
  include SchoolgirlUniform::Wizard

  def finish
    render plain: "Saved #{finished_result[:kind]} #{finished_result['username']}"
  end
end
