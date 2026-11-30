class User < ApplicationRecord
  has_secure_password reset_token: false
  has_many :sessions, dependent: :destroy
  has_many :quizzes, dependent: :destroy, inverse_of: :user

  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  validates :email_address, presence: true, uniqueness: true, length: { maximum: 254 },
    format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :password_confirmation, presence: true, if: -> { password.present? && password_confirmation.nil? }
end
