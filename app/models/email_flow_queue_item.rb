# frozen_string_literal: true

class EmailFlowQueueItem < ActiveRecord::Base
  self.table_name = "email_flow_queue"

  STATUSES = %w[queued processing sent failed skipped_unsubscribed].freeze

  belongs_to :flow,       class_name: "EmailFlow",           foreign_key: "email_flow_id"
  belongs_to :step,       class_name: "EmailFlowStep",       foreign_key: "email_flow_step_id"
  belongs_to :enrollment, class_name: "EmailFlowEnrollment", foreign_key: "email_flow_enrollment_id"

  validates :status, inclusion: { in: STATUSES }

  scope :queued,     -> { where(status: "queued") }
  scope :processing, -> { where(status: "processing") }
  scope :due,        -> { where("not_before <= ?", Time.now) }
end
