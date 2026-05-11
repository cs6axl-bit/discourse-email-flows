# frozen_string_literal: true

module EmailFlows
  module CategoryWatchHandler
    def self.enroll_if_eligible(user_id, category_id)
      flows = EmailFlow.enabled.where(trigger_category_id: category_id)
      return if flows.empty?

      user = User.find_by(id: user_id)
      return unless user&.email.present?
      return if user.suspended?

      flows.each { |flow| enroll_user_in_flow(user, flow) }
    end

    def self.enroll_user_in_flow(user, flow)
      return if EmailFlowEnrollment.exists?(email_flow_id: flow.id, user_id: user.id)
      return unless conditions_met?(user, flow)

      first_step = flow.steps.enabled.order(step_number: :asc).first
      return unless first_step

      enrollment = nil
      ActiveRecord::Base.transaction do
        enrollment = EmailFlowEnrollment.create!(
          email_flow_id:       flow.id,
          user_id:             user.id,
          status:              "active",
          current_step_number: first_step.step_number,
          enrolled_at:         Time.now,
        )

        EmailFlowQueueItem.create!(
          email_flow_id:            flow.id,
          email_flow_step_id:       first_step.id,
          email_flow_enrollment_id: enrollment.id,
          user_id:                  user.id,
          status:                   "queued",
          not_before:               Time.now + first_step.delay_hours.hours,
        )
      end

      Rails.logger.info(
        "[EmailFlows] Enrolled user #{user.id} (#{user.email}) in flow #{flow.flow_key}"
      )
    rescue ActiveRecord::RecordNotUnique
      # concurrent enroll — ignore
    end

    def self.conditions_met?(user, flow)
      conditions = flow.enrollment_conditions

      # Excluded email domains
      if conditions["excluded_domains"].present?
        domain  = user.email.split("@").last.to_s.downcase
        excluded = Array(conditions["excluded_domains"]).map(&:downcase)
        return false if excluded.include?(domain)
      end

      # Cap on total flow emails sent to this user
      if conditions["max_total_flow_emails"].present?
        total = EmailFlowLog.where(user_id: user.id, status: "sent").count
        return false if total >= conditions["max_total_flow_emails"].to_i
      end

      # Custom SQL (appended WHERE clause on the users table)
      if conditions["custom_sql"].present?
        count = DB.query_single(
          "SELECT COUNT(*) FROM users u WHERE u.id = :uid #{conditions['custom_sql']}",
          uid: user.id,
        ).first.to_i
        return false if count == 0
      end

      true
    end
  end
end
