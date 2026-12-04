# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Changing the login email" do
  let(:password) { "hunter22!" }
  let(:user) { create :user, password: }
  let(:new_email) { "fresh@example.com" }

  def token_from_last_email
    mail = ActionMailer::Base.deliveries.last
    mail.text_part.body.decoded.match(/key=([^\s"<]+)/)[1]
  end

  def request_change(**params)
    post "/change-login", params: {login: new_email, **params}, as: :json
  end

  describe "POST /change-login" do
    before(:each) { sign_in user }

    it "emails a confirmation link to the new address and leaves the email unchanged" do
      expect { request_change(password:) }.to change { ActionMailer::Base.deliveries.count }.by(1)

      expect(response).to have_http_status(:success)
      expect(user.reload.email).not_to eq(new_email)
      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq([new_email])
      expect(mail.text_part.body.decoded).to include("/verify-login-change?key=")
    end

    it "requires the current password when the account has one" do
      expect { request_change(password: "wrong-password") }.not_to(change { ActionMailer::Base.deliveries.count })

      expect(response).to have_http_status(:unauthorized)
    end

    it "needs no password for an account without one" do
      user.update!(password_hash: nil)

      request_change

      expect(response).to have_http_status(:success)
    end

    it "rejects an address another account already uses" do
      other = create(:user)

      request_change(login: other.email, password:)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "rejects an address another account uses in a different case" do
      other = create(:user)

      request_change(login: other.email.upcase, password:)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "mails the new address lowercase" do
      request_change(login: "Fresh@Example.com", password:)

      expect(ActionMailer::Base.deliveries.last.to).to eq(["fresh@example.com"])
    end
  end

  describe "POST /verify-login-change" do
    before(:each) do
      sign_in user
      request_change(password:)
      sign_out
    end

    it "changes the email, tells the old address, and revokes refresh tokens" do
      old_email = user.email
      key = token_from_last_email
      post "/login", params: {login: old_email, password:}, as: :json
      expect(response.parsed_body["refresh_token"]).to be_present

      post "/verify-login-change", params: {key:}, as: :json

      expect(response).to have_http_status(:success)
      expect(user.reload.email).to eq(new_email)
      notice = ActionMailer::Base.deliveries.last
      expect(notice.to).to eq([old_email])
      expect(notice.text_part.body.decoded).to include(new_email)
      expect(ActiveRecord::Base.connection.select_value(
               "SELECT COUNT(*) FROM account_jwt_refresh_keys WHERE user_id = #{user.id.to_i}"
             )).to eq(0)
    end

    it "rejects an invalid key" do
      expect do
        post "/verify-login-change", params: {key: "bogus"}, as: :json
      end.not_to(change { user.reload.email })

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
