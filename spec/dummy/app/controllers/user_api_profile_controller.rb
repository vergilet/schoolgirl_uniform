# Keys the answers by the signed-in user instead of a client token, as the
# "JSON API" wiki page shows.
class UserApiProfileController < ApiProfileController
  private

  def current_user_id
    request.headers["X-User-Id"].presence || head(:unauthorized)
  end

  def wizard_token
    "user-#{current_user_id}"
  end
end
