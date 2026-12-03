# frozen_string_literal: true

# Sends Rodauth's account-lifecycle emails (verification, login change, password reset) in
# the recipient's stored locale.

class RodauthMailer < ApplicationMailer
  def verify_account(email, link, locale=nil)
    @link = link
    I18n.with_locale(locale.presence || I18n.default_locale) do
      mail(to: email, subject: I18n.t("rodauth_mailer.verify_account.subject"))
    end
  end

  def verify_login_change(email, link, locale=nil)
    @link = link
    I18n.with_locale(locale.presence || I18n.default_locale) do
      mail(to: email, subject: I18n.t("rodauth_mailer.verify_login_change.subject"))
    end
  end

  def login_changed(email, new_email, locale=nil)
    @new_email = new_email
    I18n.with_locale(locale.presence || I18n.default_locale) do
      mail(to: email, subject: I18n.t("rodauth_mailer.login_changed.subject"))
    end
  end

  def reset_password(email, link, locale=nil)
    @link = link
    I18n.with_locale(locale.presence || I18n.default_locale) do
      mail(to: email, subject: I18n.t("rodauth_mailer.reset_password.subject"))
    end
  end
end
