# frozen_string_literal: true

module Jobs
  class EmailFlowSendBatch < ::Jobs::Base
    sidekiq_options retry: false

    def execute(args)
      queue_ids = args[:queue_ids]
      return if queue_ids.blank?

      target_per_min = SiteSetting.email_flows_target_per_minute.to_i
      redis_key      = "ef_sent_#{Time.now.strftime('%Y%m%d%H%M')}"

      EmailFlowQueueItem
        .where(id: queue_ids, status: "processing")
        .includes(:flow, :step, :enrollment)
        .each do |item|
          # Rate limiting via Redis counter per minute bucket
          if target_per_min > 0
            sent_this_minute = Discourse.redis.incr(redis_key).to_i
            Discourse.redis.expire(redis_key, 120)
            if sent_this_minute > target_per_min
              # Re-queue for next minute
              item.update!(
                status:    "queued",
                locked_at: nil,
                not_before: 1.minute.from_now,
              )
              next
            end
          end

          process_item(item)
        end
    end

    private

    def process_item(item)
      enrollment = item.enrollment

      if enrollment.status != "active"
        item.update!(status: "skipped_unsubscribed")
        return
      end

      user = User.find_by(id: item.user_id)
      unless user&.email.present?
        fail_item(item, "User #{item.user_id} not found or has no email")
        return
      end

      if user.suspended? || !user.active?
        item.update!(status: "skipped_unsubscribed")
        return
      end

      step = item.step
      flow = item.flow

      begin
        message = EmailFlowMailer.flow_email(user, step, flow)
        message.deliver_now

        now = Time.now
        item.update!(status: "sent", sent_at: now)
        enrollment.update!(last_sent_at: now, current_step_number: step.step_number)

        EmailFlowLog.create!(
          email_flow_id:       flow.id,
          email_flow_step_id:  step.id,
          email_flow_queue_id: item.id,
          user_id:             user.id,
          email:               user.email,
          status:              "sent",
          subject_line:        step.subject_line,
          sent_at:             now,
        )

        queue_next_step(flow, step, enrollment, user)
      rescue => e
        handle_send_error(item, flow, step, user, e)
      end
    end

    def queue_next_step(flow, current_step, enrollment, user)
      next_step = flow.steps.enabled.where("step_number > ?", current_step.step_number)
                                    .order(step_number: :asc).first

      if next_step
        EmailFlowQueueItem.create!(
          email_flow_id:            flow.id,
          email_flow_step_id:       next_step.id,
          email_flow_enrollment_id: enrollment.id,
          user_id:                  user.id,
          status:                   "queued",
          not_before:               Time.now + next_step.delay_hours.hours,
        )
      else
        enrollment.update!(status: "completed")
        Rails.logger.info(
          "[EmailFlows] Enrollment #{enrollment.id} completed (user #{user.id}, flow #{flow.flow_key})"
        )
      end
    end

    def fail_item(item, message)
      item.update!(status: "failed", last_error: message)
      Rails.logger.warn("[EmailFlows] #{message}")
    end

    def handle_send_error(item, flow, step, user, error)
      max_attempts = SiteSetting.email_flows_max_attempts
      new_attempts = item.attempts + 1

      if new_attempts >= max_attempts
        item.update!(status: "failed", attempts: new_attempts, last_error: error.message)
      else
        backoff = (2**new_attempts).minutes
        item.update!(
          status:     "queued",
          attempts:   new_attempts,
          last_error: error.message,
          locked_at:  nil,
          not_before: Time.now + backoff,
        )
      end

      EmailFlowLog.create!(
        email_flow_id:       flow.id,
        email_flow_step_id:  step.id,
        email_flow_queue_id: item.id,
        user_id:             user&.id,
        email:               user&.email,
        status:              "failed",
        subject_line:        step.subject_line,
        error_message:       error.message,
      )

      Rails.logger.error(
        "[EmailFlows] Failed to send item #{item.id} to user #{item.user_id}: #{error.message}"
      )
    end
  end
end
