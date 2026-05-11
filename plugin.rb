# frozen_string_literal: true

# name: discourse-email-flows
# about: Trigger-based email drip campaigns for warming up inactive users
# version: 0.1.0
# authors: axlsteve87
# url: https://github.com/cs6axl-bit/discourse-email-flows

enabled_site_setting :email_flows_enabled

register_asset "javascripts/discourse/email-flows-route-map.js"

Discourse::Application.routes.draw do
  scope "/admin", constraints: StaffConstraint.new do
    scope "/plugins" do
      get    "/email-flows"                                   => "admin/email_flows#index",          constraints: StaffConstraint.new
      post   "/email-flows"                                   => "admin/email_flows#create",         constraints: StaffConstraint.new
      put    "/email-flows/:id/enable"                        => "admin/email_flows#enable",         constraints: StaffConstraint.new
      put    "/email-flows/:id/disable"                       => "admin/email_flows#disable",        constraints: StaffConstraint.new
      delete "/email-flows/:id"                               => "admin/email_flows#destroy",        constraints: StaffConstraint.new
      get    "/email-flows/:id/enrollments"                   => "admin/email_flows#enrollments",    constraints: StaffConstraint.new
      get    "/email-flows/:id/count_eligible"                => "admin/email_flows#count_eligible", constraints: StaffConstraint.new
      post   "/email-flows/:id/test_send"                     => "admin/email_flows#test_send",      constraints: StaffConstraint.new
      post   "/email-flows/:id/steps"                         => "admin/email_flows#create_step",    constraints: StaffConstraint.new
      put    "/email-flows/:id/steps/:step_id"                => "admin/email_flows#update_step",    constraints: StaffConstraint.new
      delete "/email-flows/:id/steps/:step_id"                => "admin/email_flows#destroy_step",   constraints: StaffConstraint.new
    end
  end
end

after_initialize do
  require_relative "app/models/email_flow"
  require_relative "app/models/email_flow_step"
  require_relative "app/models/email_flow_enrollment"
  require_relative "app/models/email_flow_queue_item"
  require_relative "app/models/email_flow_log"
  require_relative "app/controllers/admin/email_flows_controller"
  require_relative "app/jobs/scheduled/email_flow_poller"
  require_relative "app/jobs/regular/email_flow_send_batch"
  require_relative "app/mailers/email_flow_mailer"
  require_relative "lib/email_flows/category_watch_handler"

  # Enroll users when they start watching a category that has an active flow
  CategoryUser.class_eval do
    after_commit :check_email_flow_enrollment, on: %i[create update]

    def check_email_flow_enrollment
      return unless SiteSetting.email_flows_enabled
      return unless notification_level == CategoryUser.notification_levels[:watching]

      ::EmailFlows::CategoryWatchHandler.enroll_if_eligible(user_id, category_id)
    end
  end
end
