# frozen_string_literal: true

require "rails_helper"

RSpec.describe "POST /password-resets with Turnstile" do
  let(:user) { create :user }

  context "when Turnstile verification succeeds" do
    before(:each) do
      allow(TurnstileVerifier).to receive(:verify).
          and_return(TurnstileVerifier::Result.new(success?: true, error_codes: []))
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("cypress"))
    end

    it "sends a password-reset email" do
      expect(TurnstileVerifier).to receive(:verify).with("tok", anything)
      post "/password-resets", params: {login: user.email, turnstile_token: "tok"}, as: :json
      expect(response).to have_http_status(:no_content)
      expect(ActionMailer::Base.deliveries.last).to be_present
    end

    it "finds the account regardless of the case typed" do
      user
      ActionMailer::Base.deliveries.clear
      post "/password-resets", params: {login: user.email.upcase, turnstile_token: "tok"}, as: :json
      expect(ActionMailer::Base.deliveries.last.to).to eq([user.email])
    end

    context "with an unverified account" do
      let(:unverified) { create :user, :unverified }

      def request_reset
        post "/password-resets", params: {login: unverified.email, turnstile_token: "tok"}, as: :json
      end

      def verification_key_sent_at(time)
        ActiveRecord::Base.connection.
            execute("INSERT INTO account_verification_keys (id, key, email_last_sent) VALUES (#{unverified.id}, 'k', '#{time.utc.iso8601}')")
      end

      it "sends its verification link instead" do
        verification_key_sent_at(1.hour.ago)
        ActionMailer::Base.deliveries.clear
        request_reset
        expect(response).to have_http_status(:no_content)
        expect(ActionMailer::Base.deliveries.last.text_part.body.decoded).to include("/verify-account?key=")
      end

      it "does not resend the link within Rodauth's resend window" do
        verification_key_sent_at(1.minute.ago)
        ActionMailer::Base.deliveries.clear
        request_reset
        expect(response).to have_http_status(:no_content)
        expect(ActionMailer::Base.deliveries).to be_empty
      end
    end
  end

  context "when Turnstile verification fails" do
    before(:each) do
      allow(TurnstileVerifier).to receive(:verify).
          and_return(TurnstileVerifier::Result.new(success?: false, error_codes: %w[invalid-input-response]))
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("cypress"))
    end

    it "returns 400 and does not send an email" do
      ActionMailer::Base.deliveries.clear
      post "/password-resets", params: {login: user.email, turnstile_token: "bad"}, as: :json
      expect(response).to have_http_status(:bad_request)
      expect(ActionMailer::Base.deliveries).to be_empty
    end
  end
end
