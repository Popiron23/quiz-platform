class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[new create]
  before_action :redirect_if_authenticated, only: %i[new create]

  rate_limit to: 10, within: 3.minutes, only: :create, with: -> do
    redirect_to new_session_url, alert: "Слишком много попыток входа. Попробуй через несколько минут.", status: :see_other
  end

  def new
  end

  def create
    credentials = params.permit(:email_address, :password)
    @email_address = credentials[:email_address] if credentials[:email_address].is_a?(String)
    password = credentials[:password]
    user = authenticate(password)

    if user
      start_new_session_for(user)
      redirect_to after_authentication_url, status: :see_other
    else
      flash.now[:alert] = "Проверь адрес почты и пароль."
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    terminate_session
    redirect_to root_url, notice: "Ты вышел из аккаунта.", status: :see_other
  end

  private

  def authenticate(password)
    return unless @email_address.present? && password.is_a?(String)
    return if password.bytesize > ActiveModel::SecurePassword::MAX_PASSWORD_LENGTH_ALLOWED

    User.authenticate_by(email_address: @email_address, password: password)
  end
end
