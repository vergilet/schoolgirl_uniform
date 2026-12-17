# frozen_string_literal: true

namespace :schoolgirl_uniform do
  desc "Delete expired drafts of the :database store (see SchoolgirlUniform.purge_expired_drafts)"
  task purge_drafts: :environment do
    deleted = SchoolgirlUniform.purge_expired_drafts
    puts "Deleted #{deleted} expired schoolgirl_uniform #{deleted == 1 ? 'draft' : 'drafts'}."
  end
end
