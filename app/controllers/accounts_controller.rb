# frozen_string_literal: true

# RESTful controller for viewing and managing the current User's account.

class AccountsController < ApplicationController
  before_action :authenticate_user!

  SCALAR_ACCOUNT_KEYS = %i[name locale venmo_handle paypal_handle cashapp_cashtag].freeze

  # GET /account
  def show
    render json: account_json(current_user)
  end

  # PUT/PATCH /account
  def update
    current_user.assign_attributes(account_params) if scalar_account_params?
    if (raw_prefs = params.dig(:user, :notification_preferences))
      current_user.notification_preferences = NotificationPreferences.sanitize(raw_prefs.to_unsafe_h)
    end

    current_user.push_prompt_dismissed_at ||= Time.current if dismiss_push_prompt?

    if current_user.save
      render json: account_json(current_user)
    else
      render json: {errors: current_user.errors}, status: :unprocessable_content
    end
  end

  # DELETE /account
  def destroy
    if current_user.destroy
      head :no_content
    else
      render json: {error: I18n.t("accounts.errors.has_history")}, status: :unprocessable_content
    end
  end

  private

  def scalar_account_params?
    user_params = params[:user]
    user_params.present? && SCALAR_ACCOUNT_KEYS.any? { |k| user_params.key?(k) }
  end

  def dismiss_push_prompt?
    ActiveModel::Type::Boolean.new.cast(params.dig(:user, :dismiss_push_prompt))
  end

  def account_params
    params.expect(user: SCALAR_ACCOUNT_KEYS)
  end

  def account_json(user)
    {
        name:                     user.name,
        email:                    user.email,
        has_password:             user.password_hash.present?,
        locale:                   user.locale,
        venmo_handle:             user.venmo_handle,
        paypal_handle:            user.paypal_handle,
        cashapp_cashtag:          user.cashapp_cashtag,
        passkeys:                 user.webauthn_keys.order(:last_use).map do |k|
          {id: k.webauthn_id, label: k.label, last_used_at: k.last_use}
        end,
        notification_preferences: user.notification_preferences_object.as_json,
        push_prompt_dismissed_at: user.push_prompt_dismissed_at&.iso8601(3),
        vapid_public_key:         Rails.application.credentials.dig(:vapid, :public_key)
    }
  end
end
