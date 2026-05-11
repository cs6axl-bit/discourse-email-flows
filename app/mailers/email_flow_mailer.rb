# frozen_string_literal: true

class EmailFlowMailer < ActionMailer::Base
  helper :application

  def flow_email(user, step, flow)
    @user        = user
    @step        = step
    @flow        = flow
    @site_name   = SiteSetting.title
    @site_url    = Discourse.base_url
    @body_html   = step.email_body_html
    @preheader   = step.preheader_line

    unsubscribe_key    = UnsubscribeKey.create_key_for(user, UnsubscribeKey::DIGEST_TYPE)
    @unsubscribe_url   = "#{Discourse.base_url}/email/unsubscribe/#{unsubscribe_key}"

    from_address = SiteSetting.email_flows_from_address.presence ||
                   SiteSetting.notification_email

    headers(
      "X-Discourse-Plugin"    => "discourse-email-flows",
      "X-Email-Flow-Key"      => flow.flow_key,
      "X-Email-Flow-Step"     => step.step_number.to_s,
      "List-Unsubscribe"      => "<#{@unsubscribe_url}>",
      "List-Unsubscribe-Post" => "List-Unsubscribe=One-Click",
    )

    mail(
      to:      user.email,
      from:    from_address,
      subject: step.subject_line,
    )
  end
end
