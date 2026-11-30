module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
    helper_method :authenticated?
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private

  def authenticated?
    resume_session.present?
  end

  def require_authentication
    return if authenticated?

    session[:return_to_after_authenticating] = request.fullpath if request.get?
    redirect_to new_session_path, status: :see_other
  end

  def redirect_if_authenticated
    redirect_to quizzes_path if authenticated?
  end

  def resume_session
    Current.session ||= Session.find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
  end

  def after_authentication_url
    url_from(session.delete(:return_to_after_authenticating)) || quizzes_url
  end

  def start_new_session_for(user)
    Current.session = user.sessions.create!

    return_to = session[:return_to_after_authenticating]
    reset_session
    session[:return_to_after_authenticating] = return_to if return_to

    cookies.signed[:session_id] = { value: Current.session.id, httponly: true, same_site: :lax, secure: request.ssl? }
  end

  def terminate_session
    Current.session.destroy!
    Current.session = nil
    cookies.delete(:session_id)
    reset_session
  end
end
