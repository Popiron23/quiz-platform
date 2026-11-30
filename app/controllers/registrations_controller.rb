class RegistrationsController < ApplicationController
  allow_unauthenticated_access
  before_action :redirect_if_authenticated

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if save_user
      start_new_session_for(@user)
      redirect_to after_authentication_url, notice: "Аккаунт создан.", status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  private

  def user_params
    params.expect(user: %i[email_address password password_confirmation])
  end

  def save_user
    @user.save
  rescue ActiveRecord::RecordNotUnique
    @user.errors.add(:email_address, :taken)
    false
  end
end
